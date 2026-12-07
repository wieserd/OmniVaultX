import Foundation
import CoreGraphics
import PDFKit

public enum PublishICCProfileOption: Identifiable, Hashable, Sendable {
    case none
    case profile(name: String, path: String)

    public var id: String {
        switch self {
        case .none: return "none"
        case .profile(_, let path): return path
        }
    }

    public var displayName: String {
        switch self {
        case .none: return "Preserve Chapter PDFs (Lossless / IngramSpark)"
        case .profile(let name, _): return name
        }
    }

    public var filePath: String? {
        switch self {
        case .none: return nil
        case .profile(_, let path): return path
        }
    }

    public static func discoverCMYKProfiles() -> [PublishICCProfileOption] {
        let fm = FileManager.default
        let roots = [
            "/Library/ColorSync/Profiles",
            "/System/Library/ColorSync/Profiles"
        ]
        let cmykKeywords = [
            "cmyk", "coated", "uncoated", "fogra", "swop", "gracol", "japan", "eci"
        ]

        var seenPaths = Set<String>()
        var discovered: [(name: String, path: String)] = []

        for root in roots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for filename in items {
                let lower = filename.lowercased()
                guard lower.hasSuffix(".icc") || lower.hasSuffix(".icm") else { continue }
                guard cmykKeywords.contains(where: { lower.contains($0) }) else { continue }

                let fullPath = (root as NSString).appendingPathComponent(filename)
                let stdPath = URL(fileURLWithPath: fullPath).standardizedFileURL.path
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: stdPath, isDirectory: &isDir), !isDir.boolValue else { continue }
                guard !seenPaths.contains(stdPath) else { continue }
                seenPaths.insert(stdPath)

                let baseName = (filename as NSString).deletingPathExtension
                discovered.append((name: baseName, path: stdPath))
            }
        }

        discovered.sort { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        return [.none] + discovered.map { PublishICCProfileOption.profile(name: $0.name, path: $0.path) }
    }
}

public struct PreFlightChapterSummary: Identifiable, Sendable {
    public var id: String { chapter.id }
    public let chapter: StoryChapter
    public let chapterIndex: Int
    public let totalPlaced: Int
    public let finishedCount: Int
    public let unfinishedCount: Int
    public let reworkCount: Int
    public let upscalingCount: Int
    public let openCount: Int
    public let speechBubblesDoneCount: Int
    public let fullyCompleteCount: Int
    public let missingFileCount: Int
    public let lowResCount: Int

    // Linked chapter production files
    public let affinityFilePath: String?
    public let isAffinityFilePresent: Bool
    public let affinityModifiedAt: Date?
    public let chapterPdfPath: String?
    public let isChapterPdfPresent: Bool
    public let chapterPdfPageCount: Int
    public let chapterPdfFileSize: Int64
    public let chapterPdfModifiedAt: Date?

    public var isChapterFinished: Bool {
        totalPlaced > 0 && unfinishedCount == 0 && missingFileCount == 0
    }

    public var completionRatio: Double {
        totalPlaced == 0 ? 0.0 : Double(finishedCount) / Double(totalPlaced)
    }

    public var isPdfReady: Bool {
        chapterPdfPath != nil && isChapterPdfPresent && chapterPdfPageCount > 0
    }

    public var isChapterPdfOutdated: Bool {
        guard isAffinityFilePresent,
              isPdfReady,
              let affDate = affinityModifiedAt,
              let pdfDate = chapterPdfModifiedAt else {
            return false
        }
        return affDate.timeIntervalSince(pdfDate) > 2.0
    }

    public var affinityFilename: String? {
        guard let path = affinityFilePath, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path).lastPathComponent
    }

    public var chapterPdfFilename: String? {
        guard let path = chapterPdfPath, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path).lastPathComponent
    }

    public var chapterPdfSizeText: String {
        guard chapterPdfFileSize > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: chapterPdfFileSize, countStyle: .file)
    }
}

public struct PreFlightReport: Sendable {
    public let chapterSummaries: [PreFlightChapterSummary]
    public let totalPlaced: Int
    public let finishedCount: Int
    public let unfinishedCount: Int
    public let reworkCount: Int
    public let upscalingCount: Int
    public let openCount: Int
    public let speechBubblesDoneCount: Int
    public let fullyCompleteCount: Int
    public let missingFileCount: Int
    public let lowResCount: Int
    public let minWidth: Int
    public let minHeight: Int
    public let completionRatio: Double
    public let isReadyToPublish: Bool

    // Chapter PDF Pre-Flight
    public let totalChapters: Int
    public let chaptersWithAffinityCount: Int
    public let chaptersWithReadyPdfCount: Int
    public let chaptersMissingPdf: [PreFlightChapterSummary]
    public let chaptersWithOutdatedPdfCount: Int
    public let totalPdfPages: Int
    public let pdfCompletionRatio: Double
    public let isPdfMergeReady: Bool
}

public struct ChapterPDFMergeResult: Sendable {
    public let destinationURL: URL
    public let mergedChapterCount: Int
    public let totalPageCount: Int
    public let fileSize: Int64
    public let engineUsed: String

    public var fileSizeText: String {
        guard fileSize > 0 else { return "—" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

public enum PublishExportError: LocalizedError {
    case noChapters(String)
    case missingChapterPDFs([String])
    case toolNotFound(String)
    case mergeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noChapters(let msg):
            return msg
        case .missingChapterPDFs(let items):
            return "Merge blocked: \(items.count) chapter PDF(s) missing or unreadable — \(items.joined(separator: ", "))."
        case .toolNotFound(let msg):
            return msg
        case .mergeFailed(let msg):
            return msg
        }
    }
}

public struct PublishExportEngine: Sendable {

    private final class PDFPageCountCache: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [String: Int] = [:]

        func pageCount(for url: URL, fileSize: Int64, mtime: Date?) -> Int {
            let mtimeMs = mtime.map { Int64(($0.timeIntervalSince1970 * 1000.0).rounded()) } ?? 0
            let key = "\(url.path)|\(fileSize)|\(mtimeMs)"
            lock.lock()
            if let cached = storage[key] {
                lock.unlock()
                return cached
            }
            lock.unlock()

            let count = PDFDocument(url: url)?.pageCount ?? 0
            lock.lock()
            storage[key] = count
            lock.unlock()
            return count
        }
    }

    private static let pdfCache = PDFPageCountCache()

    public static func buildOrderedStoryPages(
        chapters: [StoryChapter],
        beats: [StoryBeat],
        placements: [StoryPlacement],
        assetsById: [String: VaultAsset],
        checkAssetFilesOnDisk: Bool = true
    ) -> [StoryPageEntry] {
        let fm = FileManager.default
        let sortedChapters = chapters.sorted { $0.sortOrder < $1.sortOrder }
        let beatsByChapter = Dictionary(grouping: beats, by: \.chapterId)
        let placementsByBeat = Dictionary(grouping: placements, by: \.beatId)

        var result: [StoryPageEntry] = []
        var globalNum = 0

        for (chIdx, chapter) in sortedChapters.enumerated() {
            let chBeats = (beatsByChapter[chapter.id] ?? []).sorted { $0.sortOrder < $1.sortOrder }
            for (beatIdx, beat) in chBeats.enumerated() {
                let beatPlacements = (placementsByBeat[beat.id] ?? []).sorted { $0.sortOrder < $1.sortOrder }
                for placement in beatPlacements {
                    guard let asset = assetsById[placement.assetId] else { continue }
                    globalNum += 1
                    result.append(
                        StoryPageEntry(
                            globalPageNumber: globalNum,
                            chapterIndex: chIdx,
                            chapter: chapter,
                            beatIndex: beatIdx,
                            beat: beat,
                            placement: placement,
                            asset: asset,
                            isFilePresent: checkAssetFilesOnDisk ? fm.fileExists(atPath: asset.filePath) : true
                        )
                    )
                }
            }
        }

        return result
    }

    public static func buildPreFlightReport(
        chapters: [StoryChapter],
        beats: [StoryBeat],
        placements: [StoryPlacement],
        assetsById: [String: VaultAsset],
        checkAssetFilesOnDisk: Bool = true
    ) -> PreFlightReport {
        let fm = FileManager.default
        let sortedChapters = chapters.sorted { $0.sortOrder < $1.sortOrder }
        let ordered = buildOrderedStoryPages(
            chapters: sortedChapters,
            beats: beats,
            placements: placements,
            assetsById: assetsById,
            checkAssetFilesOnDisk: checkAssetFilesOnDisk
        )
        let entriesByChapter = Dictionary(grouping: ordered, by: \.chapter.id)

        var summaries: [PreFlightChapterSummary] = []
        var totalPlaced = 0
        var totalFinished = 0
        var totalUnfinished = 0
        var totalRework = 0
        var totalUpscaling = 0
        var totalOpen = 0
        var totalBubblesDone = 0
        var totalFullyComplete = 0
        var totalMissing = 0
        var totalLowRes = 0
        var minPixels: Int64? = nil
        var minW: Int = 0
        var minH: Int = 0

        var chaptersWithAffinity = 0
        var chaptersWithReadyPdf = 0
        var missingPdfChapters: [PreFlightChapterSummary] = []
        var outdatedPdfChapters = 0
        var totalPdfPages = 0

        for (chIdx, chapter) in sortedChapters.enumerated() {
            let chEntries = entriesByChapter[chapter.id] ?? []
            var fin = 0
            var rew = 0
            var ups = 0
            var opn = 0
            var bubblesDone = 0
            var fullyComplete = 0
            var miss = 0
            var low = 0

            for entry in chEntries {
                if !entry.isFilePresent { miss += 1 }
                switch entry.asset.workflowStage {
                case .ready:
                    fin += 1
                case .rework:
                    rew += 1
                case .upscaling:
                    ups += 1
                case nil:
                    opn += 1
                }
                if entry.placement.isSpeechBubbleDone {
                    bubblesDone += 1
                    if entry.asset.isFinished {
                        fullyComplete += 1
                    }
                }

                let w = entry.asset.width
                let h = entry.asset.height
                if w > 0 && h > 0 {
                    if min(w, h) < 1200 { low += 1 }
                    let pixels = Int64(w) * Int64(h)
                    if minPixels == nil || pixels < (minPixels ?? Int64.max) {
                        minPixels = pixels
                        minW = w
                        minH = h
                    }
                }
            }

            // Inspect linked Affinity file
            let cleanAffinityPath = chapter.affinityFilePath?.trimmingCharacters(in: .whitespacesAndNewlines)
            let affinityPath = (cleanAffinityPath?.isEmpty == false) ? cleanAffinityPath : nil
            var isAffinityPresent = false
            var affinityMtime: Date? = nil
            if let affinityPath, fm.fileExists(atPath: affinityPath) {
                isAffinityPresent = true
                if let attrs = try? fm.attributesOfItem(atPath: affinityPath) {
                    affinityMtime = attrs[.modificationDate] as? Date
                }
            }
            if affinityPath != nil && isAffinityPresent {
                chaptersWithAffinity += 1
            }

            // Inspect linked Chapter PDF
            let cleanPdfPath = chapter.chapterPdfPath?.trimmingCharacters(in: .whitespacesAndNewlines)
            let pdfPath = (cleanPdfPath?.isEmpty == false) ? cleanPdfPath : nil
            var isPdfPresent = false
            var pdfPageCount = 0
            var pdfSize: Int64 = 0
            var pdfMtime: Date? = nil
            if let pdfPath, fm.fileExists(atPath: pdfPath) {
                isPdfPresent = true
                if let attrs = try? fm.attributesOfItem(atPath: pdfPath) {
                    pdfSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0
                    pdfMtime = attrs[.modificationDate] as? Date
                }
                pdfPageCount = pdfCache.pageCount(
                    for: URL(fileURLWithPath: pdfPath),
                    fileSize: pdfSize,
                    mtime: pdfMtime
                )
            }

            let unfin = chEntries.count - fin
            let summary = PreFlightChapterSummary(
                chapter: chapter,
                chapterIndex: chIdx,
                totalPlaced: chEntries.count,
                finishedCount: fin,
                unfinishedCount: unfin,
                reworkCount: rew,
                upscalingCount: ups,
                openCount: opn,
                speechBubblesDoneCount: bubblesDone,
                fullyCompleteCount: fullyComplete,
                missingFileCount: miss,
                lowResCount: low,
                affinityFilePath: affinityPath,
                isAffinityFilePresent: isAffinityPresent,
                affinityModifiedAt: affinityMtime,
                chapterPdfPath: pdfPath,
                isChapterPdfPresent: isPdfPresent,
                chapterPdfPageCount: pdfPageCount,
                chapterPdfFileSize: pdfSize,
                chapterPdfModifiedAt: pdfMtime
            )
            summaries.append(summary)

            totalPlaced += chEntries.count
            totalFinished += fin
            totalUnfinished += unfin
            totalRework += rew
            totalUpscaling += ups
            totalOpen += opn
            totalBubblesDone += bubblesDone
            totalFullyComplete += fullyComplete
            totalMissing += miss
            totalLowRes += low

            if summary.isPdfReady {
                chaptersWithReadyPdf += 1
                totalPdfPages += summary.chapterPdfPageCount
            } else {
                missingPdfChapters.append(summary)
            }
            if summary.isChapterPdfOutdated {
                outdatedPdfChapters += 1
            }
        }

        let ratio = totalPlaced == 0 ? 0.0 : Double(totalFinished) / Double(totalPlaced)
        let ready = totalPlaced > 0 && totalUnfinished == 0 && totalMissing == 0

        let totalCh = sortedChapters.count
        let pdfRatio = totalCh == 0 ? 0.0 : Double(chaptersWithReadyPdf) / Double(totalCh)
        let pdfMergeReady = totalCh > 0 && missingPdfChapters.isEmpty

        return PreFlightReport(
            chapterSummaries: summaries,
            totalPlaced: totalPlaced,
            finishedCount: totalFinished,
            unfinishedCount: totalUnfinished,
            reworkCount: totalRework,
            upscalingCount: totalUpscaling,
            openCount: totalOpen,
            speechBubblesDoneCount: totalBubblesDone,
            fullyCompleteCount: totalFullyComplete,
            missingFileCount: totalMissing,
            lowResCount: totalLowRes,
            minWidth: minW,
            minHeight: minH,
            completionRatio: ratio,
            isReadyToPublish: ready,
            totalChapters: totalCh,
            chaptersWithAffinityCount: chaptersWithAffinity,
            chaptersWithReadyPdfCount: chaptersWithReadyPdf,
            chaptersMissingPdf: missingPdfChapters,
            chaptersWithOutdatedPdfCount: outdatedPdfChapters,
            totalPdfPages: totalPdfPages,
            pdfCompletionRatio: pdfRatio,
            isPdfMergeReady: pdfMergeReady
        )
    }

    // MARK: - Strict Validation & PDF/X-1a Merge

    public static func validateChaptersForPDFMerge(
        report: PreFlightReport
    ) throws -> [(chapter: StoryChapter, pdfURL: URL, pageCount: Int)] {
        guard !report.chapterSummaries.isEmpty else {
            throw PublishExportError.noChapters("Create Story chapters and attach finished chapter PDFs before merging.")
        }

        var missingDescriptions: [String] = []
        var readyEntries: [(chapter: StoryChapter, pdfURL: URL, pageCount: Int)] = []

        for summary in report.chapterSummaries {
            if !summary.isPdfReady {
                let reason: String
                if summary.chapterPdfPath == nil || summary.chapterPdfPath?.isEmpty == true {
                    reason = "no PDF attached"
                } else if !summary.isChapterPdfPresent {
                    reason = "file missing on disk"
                } else {
                    reason = "unreadable/0-page PDF"
                }
                missingDescriptions.append(
                    String(format: "%02d · %@ (%@)", summary.chapterIndex + 1, summary.chapter.title, reason)
                )
            } else if let path = summary.chapterPdfPath {
                readyEntries.append((summary.chapter, URL(fileURLWithPath: path), summary.chapterPdfPageCount))
            }
        }

        if !missingDescriptions.isEmpty {
            throw PublishExportError.missingChapterPDFs(missingDescriptions)
        }

        return readyEntries
    }

    public static func findPythonWithPyPDF() -> (url: URL, moduleName: String)? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent("miniconda3/bin/python3"),
            home.appendingPathComponent("anaconda3/bin/python3"),
            home.appendingPathComponent("miniforge3/bin/python3"),
            URL(fileURLWithPath: "/opt/homebrew/bin/python3"),
            URL(fileURLWithPath: "/usr/local/bin/python3"),
            URL(fileURLWithPath: "/usr/bin/python3")
        ]

        let probeScript = """
        import importlib.util
        if importlib.util.find_spec('PyPDF2') is not None:
            print('PyPDF2')
        elif importlib.util.find_spec('pypdf') is not None:
            print('pypdf')
        """

        for pythonURL in candidates {
            guard fm.isExecutableFile(atPath: pythonURL.path) else { continue }
            if let res = try? runProcess(executableURL: pythonURL, arguments: ["-c", probeScript]),
               res.exitCode == 0 {
                let mod = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
                if mod == "PyPDF2" || mod == "pypdf" {
                    return (pythonURL, mod)
                }
            }
        }
        return nil
    }

    public static func findGhostscript() -> URL? {
        let fm = FileManager.default
        let candidates = [
            URL(fileURLWithPath: "/opt/homebrew/bin/gs"),
            URL(fileURLWithPath: "/usr/local/bin/gs"),
            URL(fileURLWithPath: "/usr/bin/gs")
        ]
        return candidates.first { fm.isExecutableFile(atPath: $0.path) }
    }

    public static func mergeChapterPDFs(
        report: PreFlightReport,
        destinationPDFURL: URL,
        iccProfile: PublishICCProfileOption = .none,
        documentTitle: String
    ) throws -> ChapterPDFMergeResult {
        let validated = try validateChaptersForPDFMerge(report: report)
        let expectedPages = validated.reduce(0) { $0 + $1.pageCount }
        let fm = FileManager.default

        let destDir = destinationPDFURL.deletingLastPathComponent()
        try fm.createDirectory(at: destDir, withIntermediateDirectories: true)

        let tempOutURL = destDir.appendingPathComponent(".omnivaultx_merge_\(UUID().uuidString).pdf")
        defer { try? fm.removeItem(at: tempOutURL) }

        let engineUsed: String

        switch iccProfile {
        case .none:
            guard let pythonInfo = findPythonWithPyPDF() else {
                throw PublishExportError.toolNotFound(
                    "Python with PyPDF2/pypdf was not found. Install PyPDF2 in miniconda3 or Homebrew python3."
                )
            }
            let inputPaths = validated.map(\.pdfURL.path)
            let res = try runProcess(
                executableURL: pythonInfo.url,
                arguments: ["-c", inlinePyPDFMergeScript, tempOutURL.path, documentTitle] + inputPaths
            )
            guard res.exitCode == 0 else {
                let msg = res.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                throw PublishExportError.mergeFailed(
                    msg.isEmpty ? "Python \(pythonInfo.moduleName) exited with code \(res.exitCode)." : msg
                )
            }
            engineUsed = "\(pythonInfo.moduleName) (Lossless)"

        case .profile(let profileName, let iccPath):
            guard let gsURL = findGhostscript() else {
                throw PublishExportError.toolNotFound(
                    "Ghostscript (gs) was not found at /opt/homebrew/bin/gs. Install it with 'brew install ghostscript' or use Lossless mode."
                )
            }
            guard fm.fileExists(atPath: iccPath) else {
                throw PublishExportError.toolNotFound("Selected ICC profile does not exist: \(iccPath)")
            }

            let defURL = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent("omnivaultx_pdfx_\(UUID().uuidString).ps")
            defer { try? fm.removeItem(at: defURL) }

            let psScript = buildPDFXDefPostScript(
                title: documentTitle,
                profileName: profileName,
                iccPath: iccPath
            )
            try psScript.write(to: defURL, atomically: true, encoding: .utf8)

            let args = [
                "-dPDFX=1",
                "-dBATCH",
                "-dNOPAUSE",
                "-dNOOUTERSAVE",
                "-sDEVICE=pdfwrite",
                "-dCompatibilityLevel=1.3",
                "-sProcessColorModel=DeviceCMYK",
                "-sColorConversionStrategy=CMYK",
                "-dPDFACompatibilityPolicy=1",
                "--permit-file-read=\(iccPath)",
                "-sOutputFile=\(tempOutURL.path)",
                defURL.path
            ] + validated.map(\.pdfURL.path)

            let res = try runProcess(executableURL: gsURL, arguments: args)
            guard res.exitCode == 0 else {
                let detail = res.stderr.isEmpty ? res.stdout : res.stderr
                throw PublishExportError.mergeFailed(
                    "Ghostscript PDF/X-1a merge failed: \(detail.trimmingCharacters(in: .whitespacesAndNewlines))"
                )
            }
            engineUsed = "Ghostscript PDF/X-1a (\(profileName))"
        }

        guard fm.fileExists(atPath: tempOutURL.path),
              let outDoc = PDFDocument(url: tempOutURL),
              outDoc.pageCount > 0 else {
            throw PublishExportError.mergeFailed("Merged PDF file could not be verified on disk.")
        }

        guard outDoc.pageCount == expectedPages else {
            throw PublishExportError.mergeFailed(
                "Merged PDF page count mismatch: expected \(expectedPages) pages across \(validated.count) chapters, got \(outDoc.pageCount)."
            )
        }

        if fm.fileExists(atPath: destinationPDFURL.path) {
            try fm.removeItem(at: destinationPDFURL)
        }
        try fm.moveItem(at: tempOutURL, to: destinationPDFURL)

        let attrs = try? fm.attributesOfItem(atPath: destinationPDFURL.path)
        let finalSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

        return ChapterPDFMergeResult(
            destinationURL: destinationPDFURL,
            mergedChapterCount: validated.count,
            totalPageCount: outDoc.pageCount,
            fileSize: finalSize,
            engineUsed: engineUsed
        )
    }

    // MARK: - Subprocess & PostScript Helpers

    private static let inlinePyPDFMergeScript = #"""
import sys
try:
    import PyPDF2 as pdf_lib
    from PyPDF2.generic import NameObject, TextStringObject
except ImportError:
    import pypdf as pdf_lib
    from pypdf.generic import NameObject, TextStringObject

out_path = sys.argv[1]
doc_title = sys.argv[2]
inputs = sys.argv[3:]

writer = pdf_lib.PdfWriter()
for path in inputs:
    writer.append(path)

first_reader = pdf_lib.PdfReader(inputs[0])

# Preserve OutputIntents from first PDF/X chapter if present
try:
    first_root = first_reader.trailer.get("/Root")
    if first_root is not None:
        first_root_obj = first_root.get_object()
        if "/OutputIntents" in first_root_obj:
            intents = first_root_obj["/OutputIntents"]
            writer._root_object[NameObject("/OutputIntents")] = intents.clone(writer)
except Exception:
    pass

# Preserve key PDF/X Info fields cleanly while keeping /Trapped as a PDF Name object
try:
    info_obj = writer._info.get_object()
    first_info = first_reader.trailer.get("/Info")
    first_info_obj = first_info.get_object() if first_info is not None else {}

    for key in ["/Author", "/Creator", "/Producer", "/GTS_PDFXConformance"]:
        if key in first_info_obj:
            val = first_info_obj[key]
            info_obj[NameObject(key)] = TextStringObject(str(val))

    if "/GTS_PDFXVersion" in first_info_obj:
        info_obj[NameObject("/GTS_PDFXVersion")] = TextStringObject(str(first_info_obj["/GTS_PDFXVersion"]))
    else:
        info_obj[NameObject("/GTS_PDFXVersion")] = TextStringObject("PDF/X-1a:2001")

    if doc_title:
        info_obj[NameObject("/Title")] = TextStringObject(doc_title)
    elif "/Title" in first_info_obj:
        info_obj[NameObject("/Title")] = TextStringObject(str(first_info_obj["/Title"]))

    info_obj[NameObject("/Trapped")] = NameObject("/False")
except Exception:
    pass

with open(out_path, "wb") as f:
    writer.write(f)
"""#

    private static func escapePostScriptString(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "(", with: "\\(")
            .replacingOccurrences(of: ")", with: "\\)")
    }

    private static func buildPDFXDefPostScript(
        title: String,
        profileName: String,
        iccPath: String
    ) -> String {
        let escapedTitle = escapePostScriptString(title.isEmpty ? "Comic Volume" : title)
        let escapedProfile = escapePostScriptString(profileName)
        let escapedPath = escapePostScriptString(iccPath)

        return """
        %!
        /GTS_PDFXVersion (PDF/X-1a:2001) def
        [ /GTS_PDFXVersion (PDF/X-1a:2001)
          /Title (\(escapedTitle))
          /Trapped /False
        /DOCINFO pdfmark

        /ICCProfile (\(escapedPath)) def
        [/_objdef {icc_PDFX} /type /stream /OBJ pdfmark
        [{icc_PDFX} << /N 4 >> /PUT pdfmark
        [{icc_PDFX} ICCProfile (r) file /PUT pdfmark

        [/_objdef {OutputIntent_PDFX} /type /dict /OBJ pdfmark
        [{OutputIntent_PDFX} <<
          /Type /OutputIntent
          /S /GTS_PDFX
          /OutputCondition (\(escapedProfile))
          /Info (\(escapedProfile))
          /OutputConditionIdentifier (Custom)
          /RegistryName (http://www.color.org)
          /DestOutputProfile {icc_PDFX}
        >> /PUT pdfmark
        [{Catalog} <</OutputIntents [ {OutputIntent_PDFX} ]>> /PUT pdfmark
        """
    }

    private static func runProcess(
        executableURL: URL,
        arguments: [String]
    ) throws -> (exitCode: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()

        let group = DispatchGroup()
        var stdoutData = Data()
        var stderrData = Data()

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        group.wait()
        process.waitUntilExit()

        let out = String(data: stdoutData, encoding: .utf8) ?? ""
        let err = String(data: stderrData, encoding: .utf8) ?? ""
        return (process.terminationStatus, out, err)
    }
}
