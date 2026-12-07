import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import PDFKit

extension VaultStore {

    // MARK: - Finish Progress & Final Publish Exports

    public var orderedStoryPages: [StoryPageEntry] {
        PublishExportEngine.buildOrderedStoryPages(
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements,
            assetsById: assetsById
        )
    }

    public var finishedStoryPlacementCount: Int {
        orderedStoryPages.filter { $0.asset.isFinished }.count
    }

    public var unfinishedStoryPlacementCount: Int {
        orderedStoryPages.filter { !$0.asset.isFinished }.count
    }

    public var selectedFinishPage: StoryPageEntry? {
        if let pid = selectedFinishPlacementId,
           let match = orderedStoryPages.first(where: { $0.id == pid }) {
            return match
        }
        return orderedStoryPages.first
    }

    public func finishedCount(forChapterId chapterId: String) -> Int {
        orderedStoryPages.filter { $0.chapter.id == chapterId && $0.asset.isFinished }.count
    }

    public func finishedCount(forBeatId beatId: String) -> Int {
        orderedStoryPages.filter { $0.beat.id == beatId && $0.asset.isFinished }.count
    }

    public var preFlightReport: PreFlightReport {
        PublishExportEngine.buildPreFlightReport(
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements,
            assetsById: assetsById
        )
    }


    public func toggleAssetFinished(_ asset: VaultAsset) {
        let nextStage: WorkflowStage? = asset.isFinished ? nil : .ready
        setWorkflowStage(nextStage, forAssetIds: [asset.id])
    }

    public func markChapterFinished(_ chapter: StoryChapter, finished: Bool) {
        let chPages = orderedStoryPages.filter { $0.chapter.id == chapter.id }
        let assetIds = Set(chPages.map(\.asset.id))
        guard !assetIds.isEmpty else {
            showToast("No placed pages in '\(chapter.title)'.")
            return
        }
        setWorkflowStage(finished ? .ready : nil, forAssetIds: assetIds)
    }

    public func togglePlacementSpeechBubbleDone(_ placement: StoryPlacement) {
        setPlacementSpeechBubbleDone(placement, done: !placement.isSpeechBubbleDone)
    }

    public func setPlacementSpeechBubbleDone(_ placement: StoryPlacement, done: Bool) {
        let chapterId = storyBeats.first(where: { $0.id == placement.beatId })?.chapterId
        let beforeLettered = chapterId.map { effectiveLetteredPagesCount(forChapterId: $0) } ?? 0

        do {
            try repository.setPlacementSpeechBubbleDone(placementId: placement.id, done: done)
            if let chId = chapterId,
               let ch = storyChapters.first(where: { $0.id == chId }),
               (ch.isLetteringComplete || ch.letteredPagesOverride != nil) {
                try repository.setChapterLetteringProgress(
                    chapterId: chId,
                    isComplete: false,
                    letteredPagesOverride: nil
                )
            }
            if let projectId = selectedProject?.id {
                storyPlacements = try repository.fetchPlacements(projectId: projectId)
                storyChapters = try repository.fetchChapters(projectId: projectId)
                if let chId = chapterId {
                    let afterLettered = effectiveLetteredPagesCount(forChapterId: chId)
                    let delta = afterLettered - beforeLettered
                    if delta != 0 {
                        try? repository.logProductionActivity(
                            projectId: projectId,
                            type: .speechBubbles,
                            delta: delta,
                            dayKey: PublishPlannerEngine.dayKey(for: Date()),
                            chapterId: chId
                        )
                        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
                        let sinceKey = PublishPlannerEngine.dayKey(for: thirtyDaysAgo)
                        productionActivityLogs = (try? repository.fetchProductionActivityLogs(projectId: projectId, sinceDayKey: sinceKey)) ?? productionActivityLogs
                    }
                }
            }
        } catch {
            showToast("Could not update Speech Bubbles status: \(error.localizedDescription)")
        }
    }

    public func setChapterSpeechBubbles(_ chapter: StoryChapter, done: Bool) {
        let chPages = orderedStoryPages.filter { $0.chapter.id == chapter.id }
        guard !chPages.isEmpty else {
            showToast("No placed pages in '\(chapter.title)'.")
            return
        }

        let beforeLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
        do {
            try repository.setChapterPlacementsSpeechBubbleDone(chapterId: chapter.id, done: done)
            try repository.setChapterLetteringProgress(
                chapterId: chapter.id,
                isComplete: false,
                letteredPagesOverride: nil
            )
            if let projectId = selectedProject?.id {
                storyPlacements = try repository.fetchPlacements(projectId: projectId)
                storyChapters = try repository.fetchChapters(projectId: projectId)
                let afterLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
                let delta = afterLettered - beforeLettered
                if delta != 0 {
                    try? repository.logProductionActivity(
                        projectId: projectId,
                        type: .speechBubbles,
                        delta: delta,
                        dayKey: PublishPlannerEngine.dayKey(for: Date()),
                        chapterId: chapter.id
                    )
                    let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
                    let sinceKey = PublishPlannerEngine.dayKey(for: thirtyDaysAgo)
                    productionActivityLogs = (try? repository.fetchProductionActivityLogs(projectId: projectId, sinceDayKey: sinceKey)) ?? productionActivityLogs
                }
            }
            showToast(done
                ? "Marked all pages in '\(chapter.title)' as Bubbles Done."
                : "Cleared Speech Bubbles status in '\(chapter.title)'.")
        } catch {
            showToast("Could not update chapter Speech Bubbles: \(error.localizedDescription)")
        }
    }

    public var availablePublishICCProfiles: [PublishICCProfileOption] {
        var options = PublishICCProfileOption.discoverCMYKProfiles()
        for custom in customPublishICCProfiles where !options.contains(where: { $0.id == custom.id }) {
            options.append(custom)
        }
        return options
    }

    public func attachAffinityFile(to chapter: StoryChapter, url: URL) {
        let ext = url.pathExtension.lowercased()
        let allowedExts = Set(["afpub", "afdesign", "afphoto"])
        guard allowedExts.contains(ext) else {
            showToast("Unsupported Affinity file '.\(ext)'. Use .afpub, .afdesign, or .afphoto.")
            return
        }
        let stdPath = url.standardizedFileURL.path
        guard FileManager.default.fileExists(atPath: stdPath) else {
            showToast("Affinity file does not exist on disk.")
            return
        }
        do {
            try repository.setChapterAffinityFile(chapterId: chapter.id, filePath: stdPath)
            reloadStory()
            publishMergeErrorMessage = nil
            showToast("Linked '\(url.lastPathComponent)' to '\(chapter.title)'.")
        } catch {
            showToast("Could not link Affinity file: \(error.localizedDescription)")
        }
    }

    public func chooseAffinityFile(for chapter: StoryChapter) {
        let panel = NSOpenPanel()
        panel.title = "Link Affinity Project for '\(chapter.title)'"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        let types = ["afpub", "afdesign", "afphoto"].compactMap { UTType(filenameExtension: $0) }
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        if panel.runModal() == .OK, let url = panel.url {
            attachAffinityFile(to: chapter, url: url)
        }
    }

    public func unlinkAffinityFile(from chapter: StoryChapter) {
        do {
            try repository.setChapterAffinityFile(chapterId: chapter.id, filePath: nil)
            reloadStory()
            showToast("Unlinked Affinity file from '\(chapter.title)'.")
        } catch {
            showToast("Unlink error: \(error.localizedDescription)")
        }
    }

    public func openChapterAffinityFile(_ chapter: StoryChapter) {
        guard let path = chapter.affinityFilePath, !path.isEmpty else {
            showToast("No Affinity file linked for '\(chapter.title)'.")
            return
        }
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            showToast("Linked Affinity file not found on disk: \(url.lastPathComponent)")
            return
        }
        if let custom = customExternalEditorApp {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open([url], withApplicationAt: custom.url, configuration: config) { [weak self] _, error in
                if let error {
                    Task { @MainActor [weak self] in
                        self?.showToast("Could not open in \(custom.name): \(error.localizedDescription)")
                    }
                }
            }
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    public func attachChapterPDF(to chapter: StoryChapter, url: URL) {
        guard url.pathExtension.lowercased() == "pdf" else {
            showToast("Please select a .pdf file for '\(chapter.title)'.")
            return
        }
        let stdURL = url.standardizedFileURL
        guard FileManager.default.fileExists(atPath: stdURL.path) else {
            showToast("PDF file not found on disk.")
            return
        }
        guard let pdfDoc = PDFDocument(url: stdURL), pdfDoc.pageCount > 0 else {
            showToast("'\(url.lastPathComponent)' could not be read as a valid multi-page PDF.")
            return
        }

        do {
            let finalPath: String
            if copyImportedChapterPDFs, let project = selectedProject {
                let fm = FileManager.default
                let projSlug = ImageIntegrityEngine.slugify(project.name)
                let dirSlug = projSlug.isEmpty ? project.id : projSlug
                let pdfDir = URL(fileURLWithPath: managedVaultPath, isDirectory: true)
                    .appendingPathComponent(dirSlug, isDirectory: true)
                    .appendingPathComponent("Chapter_PDFs", isDirectory: true)
                try fm.createDirectory(at: pdfDir, withIntermediateDirectories: true)

                let chIdx = storyChapters.firstIndex(where: { $0.id == chapter.id }) ?? 0
                let baseName = AffinitySyncEngine.chapterFolderName(chapter: chapter, chapterIndex: chIdx)
                let destURL = pdfDir.appendingPathComponent("\(baseName).pdf").standardizedFileURL

                if destURL.path != stdURL.path {
                    if fm.fileExists(atPath: destURL.path) {
                        try fm.removeItem(at: destURL)
                    }
                    try fm.copyItem(at: stdURL, to: destURL)
                }
                finalPath = destURL.path
            } else {
                finalPath = stdURL.path
            }

            let beforeLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
            try repository.setChapterPdfFile(chapterId: chapter.id, filePath: finalPath)
            reloadStory()
            let afterLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
            let delta = afterLettered - beforeLettered
            if delta != 0, let pid = selectedProject?.id {
                try? repository.logProductionActivity(
                    projectId: pid,
                    type: .speechBubbles,
                    delta: delta,
                    dayKey: PublishPlannerEngine.dayKey(for: Date()),
                    chapterId: chapter.id
                )
                reloadStory()
            }
            publishMergeErrorMessage = nil
            showToast("Attached PDF (\(pdfDoc.pageCount) pages) to '\(chapter.title)'.")
        } catch {
            showToast("Could not attach PDF: \(error.localizedDescription)")
        }
    }

    public func chooseChapterPDF(for chapter: StoryChapter) {
        let panel = NSOpenPanel()
        panel.title = "Attach Finished PDF for '\(chapter.title)'"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.pdf]
        if panel.runModal() == .OK, let url = panel.url {
            attachChapterPDF(to: chapter, url: url)
        }
    }

    public func unlinkChapterPDF(from chapter: StoryChapter) {
        do {
            let beforeLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
            try repository.setChapterPdfFile(chapterId: chapter.id, filePath: nil)
            reloadStory()
            let afterLettered = effectiveLetteredPagesCount(forChapterId: chapter.id)
            let delta = afterLettered - beforeLettered
            if delta != 0, let pid = selectedProject?.id {
                try? repository.logProductionActivity(
                    projectId: pid,
                    type: .speechBubbles,
                    delta: delta,
                    dayKey: PublishPlannerEngine.dayKey(for: Date()),
                    chapterId: chapter.id
                )
                reloadStory()
            }
            publishMergeErrorMessage = nil
            showToast("Removed PDF link from '\(chapter.title)'.")
        } catch {
            showToast("Remove PDF error: \(error.localizedDescription)")
        }
    }

    public func openChapterPDF(_ chapter: StoryChapter) {
        guard let path = chapter.chapterPdfPath, !path.isEmpty else {
            showToast("No PDF attached for '\(chapter.title)'.")
            return
        }
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            showToast("Attached PDF not found on disk: \(url.lastPathComponent)")
            return
        }
        NSWorkspace.shared.open(url)
    }

    public func chooseCustomICCProfile() {
        let panel = NSOpenPanel()
        panel.title = "Choose Optional CMYK ICC Profile"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        let types = ["icc", "icm"].compactMap { UTType(filenameExtension: $0) }
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let stdPath = url.standardizedFileURL.path
        let name = (url.lastPathComponent as NSString).deletingPathExtension
        let option = PublishICCProfileOption.profile(name: name, path: stdPath)
        if !availablePublishICCProfiles.contains(where: { $0.id == option.id }) {
            customPublishICCProfiles.append(option)
        }
        selectedPublishICCProfile = option
        showToast("Selected ICC profile: \(name)")
    }

    public func handleChapterPublishDrop(urls: [URL], onto chapter: StoryChapter) {
        let affinityExts = Set(["afpub", "afdesign", "afphoto"])
        var matchedAny = false

        if let pdfURL = urls.first(where: { $0.pathExtension.lowercased() == "pdf" }) {
            attachChapterPDF(to: chapter, url: pdfURL)
            matchedAny = true
        }
        if let affURL = urls.first(where: { affinityExts.contains($0.pathExtension.lowercased()) }) {
            attachAffinityFile(to: chapter, url: affURL)
            matchedAny = true
        }

        if !matchedAny {
            showToast("Drop a .pdf or Affinity (.afpub/.afdesign/.afphoto) file onto a chapter.")
        }
    }

    public func mergeFinalBookPDF() {
        guard let project = selectedProject else { return }
        let reportSnapshot = preFlightReport

        do {
            _ = try PublishExportEngine.validateChaptersForPDFMerge(report: reportSnapshot)
        } catch {
            let msg = error.localizedDescription
            publishMergeErrorMessage = msg
            showToast(msg)
            return
        }

        let panel = NSSavePanel()
        panel.title = "Merge Chapter PDFs into Final Book PDF/X-1a"
        let slug = ImageIntegrityEngine.slugify(project.name)
        panel.nameFieldStringValue = (slug.isEmpty ? "comic" : slug) + "_PDFX1a.pdf"
        panel.allowedContentTypes = [.pdf]
        guard panel.runModal() == .OK, let destURL = panel.url else { return }

        let iccProfile = selectedPublishICCProfile
        let docTitle = project.name
        publishMergeErrorMessage = nil
        isExportingPublish = true

        Task {
            do {
                let res = try await Task.detached(priority: .userInitiated) {
                    try PublishExportEngine.mergeChapterPDFs(
                        report: reportSnapshot,
                        destinationPDFURL: destURL,
                        iccProfile: iccProfile,
                        documentTitle: docTitle
                    )
                }.value
                isExportingPublish = false
                lastPublishMergeResult = res
                publishMergeErrorMessage = nil
                let exportRecord = PublishExportRecord(
                    projectId: project.id,
                    outputPath: res.destinationURL.path,
                    filename: res.destinationURL.lastPathComponent,
                    mergedChapterCount: res.mergedChapterCount,
                    totalPageCount: res.totalPageCount,
                    fileSize: res.fileSize,
                    iccProfileName: iccProfile.displayName,
                    engineUsed: res.engineUsed
                )
                try? repository.insertPublishExportRecord(exportRecord)
                publishExportHistory = (try? repository.fetchPublishExportHistory(projectId: project.id)) ?? publishExportHistory
                revealInFinder(res.destinationURL)
                showToast("Merged \(res.mergedChapterCount) chapters (\(res.totalPageCount) pages) via \(res.engineUsed).")
            } catch {
                isExportingPublish = false
                let msg = error.localizedDescription
                publishMergeErrorMessage = msg
                showToast(msg)
            }
        }
    }

    // MARK: - Publication Planner, Cover & Print Specs & Export History

    public var printSpecReport: PrintSpecReport {
        let preFlight = preFlightReport
        let autoTargetPages = preFlight.chapterSummaries.reduce(0) { $0 + max(0, $1.chapter.targetPages) }
        let effectiveTargetPages = projectPublishPlan.targetPagesOverride.map { max(0, $0) }
            ?? max(autoTargetPages, preFlight.totalPlaced)
        return PrintSpecEngine.buildReport(
            plan: projectPublishPlan,
            preFlight: preFlight,
            effectiveTargetPages: effectiveTargetPages
        )
    }

    public var publishPlannerReport: PublishPlannerReport {
        let preFlight = preFlightReport
        let quotasReport = storyQuotaReport
        let autoTargetPages = preFlight.chapterSummaries.reduce(0) { $0 + max(0, $1.chapter.targetPages) }
        let effectiveTargetPages = projectPublishPlan.targetPagesOverride.map { max(0, $0) }
            ?? max(autoTargetPages, preFlight.totalPlaced)
        let specs = PrintSpecEngine.buildReport(
            plan: projectPublishPlan,
            preFlight: preFlight,
            effectiveTargetPages: effectiveTargetPages
        )
        return PublishPlannerEngine.buildReport(
            plan: projectPublishPlan,
            settings: publishPlannerSettings,
            preFlight: preFlight,
            storyQuotaReport: quotasReport,
            assets: assets,
            activityLogs: productionActivityLogs,
            printSpec: specs
        )
    }

    /// Lightweight planner summary for the always-visible 38pt titlebar status pill (skips asset disk existence checks, cover specs & quota evaluation).
    public var titlebarPublishReport: PublishPlannerReport {
        let lightweightPreFlight = PublishExportEngine.buildPreFlightReport(
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements,
            assetsById: assetsById,
            checkAssetFilesOnDisk: false
        )
        let emptyQuotas = StoryQuotaReport(
            storyWideItems: [],
            chapterGroups: [],
            allItems: [],
            placedPageCount: lightweightPreFlight.totalPlaced,
            totalQuotas: 0,
            metQuotas: 0,
            missingQuotas: 0,
            totalRequiredHits: 0,
            totalFulfilledCappedHits: 0,
            totalMissingHits: 0
        )
        return PublishPlannerEngine.buildReport(
            plan: projectPublishPlan,
            settings: publishPlannerSettings,
            preFlight: lightweightPreFlight,
            storyQuotaReport: emptyQuotas,
            assets: assets,
            activityLogs: productionActivityLogs,
            printSpec: nil
        )
    }

    public func updateProjectPublishPlan(_ mutate: (inout ProjectPublishPlan) -> Void) {
        guard let projectId = selectedProject?.id else { return }
        var copy = (projectPublishPlan.projectId == projectId)
            ? projectPublishPlan
            : ProjectPublishPlan.defaultPlan(for: projectId)
        mutate(&copy)
        copy.updatedAt = Date().timeIntervalSince1970
        do {
            try repository.upsertProjectPublishPlan(copy)
            projectPublishPlan = copy
        } catch {
            showToast("Could not save publish plan: \(error.localizedDescription)")
        }
    }

    public func resetPublishPlannerSettings() {
        publishPlannerSettings = .default
        showToast("Publication Planner defaults restored.")
    }

    public func clearProjectPlannerOverrides() {
        updateProjectPublishPlan { plan in
            plan.clearScheduleOverrides()
        }
        showToast("Cleared per-project schedule overrides; using global Planner defaults.")
    }

    private func effectiveLetteredPagesCount(forChapterId chapterId: String) -> Int {
        guard let summary = preFlightReport.chapterSummaries.first(where: { $0.chapter.id == chapterId }) else {
            return 0
        }
        let eff = max(0, max(summary.chapter.targetPages, summary.totalPlaced))
        if summary.isPdfReady && !summary.isChapterPdfOutdated {
            return eff
        }
        if summary.speechBubblesDoneCount > 0 {
            return min(eff, summary.speechBubblesDoneCount)
        }
        if summary.chapter.isLetteringComplete {
            return eff
        }
        if let manualCount = summary.chapter.letteredPagesOverride {
            return min(eff, max(0, manualCount))
        }
        return 0
    }

    public func setChapterLetteringProgress(
        chapterId: String,
        isComplete: Bool,
        letteredPagesOverride: Int?
    ) {
        do {
            let beforeLettered = effectiveLetteredPagesCount(forChapterId: chapterId)
            try repository.setChapterLetteringProgress(
                chapterId: chapterId,
                isComplete: isComplete,
                letteredPagesOverride: letteredPagesOverride
            )
            if let projectId = selectedProject?.id {
                storyChapters = try repository.fetchChapters(projectId: projectId)
                let afterLettered = effectiveLetteredPagesCount(forChapterId: chapterId)
                let delta = afterLettered - beforeLettered
                if delta != 0 {
                    try? repository.logProductionActivity(
                        projectId: projectId,
                        type: .speechBubbles,
                        delta: delta,
                        dayKey: PublishPlannerEngine.dayKey(for: Date()),
                        chapterId: chapterId
                    )
                    let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
                    let sinceKey = PublishPlannerEngine.dayKey(for: thirtyDaysAgo)
                    productionActivityLogs = (try? repository.fetchProductionActivityLogs(projectId: projectId, sinceDayKey: sinceKey)) ?? productionActivityLogs
                }
            }
        } catch {
            showToast("Could not update chapter lettering progress: \(error.localizedDescription)")
        }
    }

    public func chooseCoverAsset(for slot: CoverSlotKind) {
        let panel = NSOpenPanel()
        panel.title = "Attach \(slot.displayName)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        var types: [UTType] = [.image, .pdf]
        for ext in ["afpub", "afdesign", "afphoto"] {
            if let ut = UTType(filenameExtension: ext) {
                types.append(ut)
            }
        }
        panel.allowedContentTypes = types
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let path = url.standardizedFileURL.path
        updateProjectPublishPlan { plan in
            switch slot {
            case .fullWrap: plan.fullWrapCoverPath = path
            case .front: plan.frontCoverPath = path
            case .back: plan.backCoverPath = path
            }
        }
        showToast("Linked \(slot.displayName): \(url.lastPathComponent)")
    }

    public func clearCoverAsset(for slot: CoverSlotKind) {
        updateProjectPublishPlan { plan in
            switch slot {
            case .fullWrap: plan.fullWrapCoverPath = nil
            case .front: plan.frontCoverPath = nil
            case .back: plan.backCoverPath = nil
            }
        }
        showToast("Cleared \(slot.displayName) attachment.")
    }

    public func copyPrintDimensionsToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(printSpecReport.affinityCopySummary, forType: .string)
        showToast("Copied trim, spine & full-wrap dimensions to clipboard.")
    }

    public func deletePublishExportRecord(_ record: PublishExportRecord) {
        do {
            try repository.deletePublishExportRecord(id: record.id)
            publishExportHistory.removeAll { $0.id == record.id }
            showToast("Removed entry from Export History.")
        } catch {
            showToast("Could not remove export record: \(error.localizedDescription)")
        }
    }

    // MARK: - Rolling SQLite Backups & Live Restore

    public var hasDatabaseBackupFolder: Bool {
        !databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var backupInventory: DatabaseBackupInventory {
        let clean = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return DatabaseBackupInventory() }
        return DatabaseBackupEngine.listBackups(in: URL(fileURLWithPath: clean, isDirectory: true))
    }

    public func chooseDatabaseBackupFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Database Backup Folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            databaseBackupFolderPath = url.path
            showToast("Backup folder set: \(url.lastPathComponent)")
        }
    }

    public func clearDatabaseBackupFolder() {
        databaseBackupFolderPath = ""
        lastHourlyBackupDate = nil
        lastTenMinuteBackupDate = nil
        lastBackupErrorMessage = nil
        showToast("Backup folder cleared (automatic backups turned off).")
    }

    public func performManualBackupNow() {
        let clean = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            showToast("Choose a backup folder in Settings first.")
            return
        }
        runBackup(tier: .manual, folderPath: clean, showFeedbackToast: true)
    }

    public func chooseRestoreBackupFile() {
        let panel = NSOpenPanel()
        panel.title = "Choose OmniVaultX SQLite Backup to Restore"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if let sqliteType = UTType(filenameExtension: "sqlite") {
            panel.allowedContentTypes = [sqliteType]
        }
        let clean = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: clean, isDirectory: true)
        }
        if panel.runModal() == .OK, let url = panel.url {
            pendingRestoreBackupURL = url
        }
    }

    public func confirmRestoreDatabaseBackup() {
        guard let backupURL = pendingRestoreBackupURL else { return }
        pendingRestoreBackupURL = nil
        isPerformingBackupOrRestore = true
        lastBackupErrorMessage = nil

        let cleanFolder = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let safetyDir = cleanFolder.isEmpty
            ? VaultRepository.defaultStorageDirectory().appendingPathComponent("PreRestoreBackups", isDirectory: true)
            : URL(fileURLWithPath: cleanFolder, isDirectory: true)
        let repo = repository

        Task {
            do {
                let safetyURL = try await Task.detached(priority: .userInitiated) {
                    try repo.restoreDatabase(fromPath: backupURL.path, safetyBackupDirectory: safetyDir)
                }.value
                isPerformingBackupOrRestore = false
                resetWorkspaceStateForProjectSwitch()
                reloadAll()
                refreshBackupDatesFromDisk()
                showToast("Restored '\(backupURL.lastPathComponent)' (safety copy: \(safetyURL.lastPathComponent)).")
            } catch {
                isPerformingBackupOrRestore = false
                let msg = error.localizedDescription
                lastBackupErrorMessage = msg
                showToast("Restore failed: \(msg)")
            }
        }
    }

    func refreshBackupDatesFromDisk() {
        let inv = backupInventory
        if let hourlyURL = inv.hourly.first,
           let vals = try? hourlyURL.resourceValues(forKeys: [.contentModificationDateKey]),
           let modDate = vals.contentModificationDate {
            lastHourlyBackupDate = modDate
        }
        if let tenURL = inv.tenMinute.first,
           let vals = try? tenURL.resourceValues(forKeys: [.contentModificationDateKey]),
           let modDate = vals.contentModificationDate {
            lastTenMinuteBackupDate = modDate
        }
    }

    func startOrUpdateAutoBackupScheduler(runStartupHourlyNow: Bool) {
        autoBackupSchedulerTask?.cancel()
        autoBackupSchedulerTask = nil

        let clean = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard autoBackupEnabled, !clean.isEmpty else { return }

        let now = Date()
        if runStartupHourlyNow {
            lastHourlyRunDate = now
            lastTenMinuteRunDate = now
            runBackup(tier: .hourly, folderPath: clean, showFeedbackToast: false)
        } else {
            if lastHourlyRunDate == .distantPast { lastHourlyRunDate = now }
            if lastTenMinuteRunDate == .distantPast { lastTenMinuteRunDate = now }
        }

        autoBackupSchedulerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard !Task.isCancelled, let self else { break }
                let folder = self.databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
                guard self.autoBackupEnabled, !folder.isEmpty else { break }

                let tick = Date()
                if tick.timeIntervalSince(self.lastHourlyRunDate) >= DatabaseBackupTier.hourly.intervalSeconds {
                    self.lastHourlyRunDate = tick
                    self.runBackup(tier: .hourly, folderPath: folder, showFeedbackToast: false)
                }
                if tick.timeIntervalSince(self.lastTenMinuteRunDate) >= DatabaseBackupTier.tenMinute.intervalSeconds {
                    self.lastTenMinuteRunDate = tick
                    self.runBackup(tier: .tenMinute, folderPath: folder, showFeedbackToast: false)
                }
            }
        }
    }

    private func runBackup(tier: DatabaseBackupTier, folderPath: String, showFeedbackToast: Bool) {
        let folderURL = URL(fileURLWithPath: folderPath, isDirectory: true)
        let repo = repository
        if showFeedbackToast {
            isPerformingBackupOrRestore = true
        }

        Task {
            do {
                let res = try await Task.detached(priority: .utility) {
                    try DatabaseBackupEngine.performBackup(repository: repo, folderURL: folderURL, tier: tier)
                }.value
                if showFeedbackToast {
                    self.isPerformingBackupOrRestore = false
                    self.showToast("Saved backup '\(res.url.lastPathComponent)'.")
                }
                self.lastBackupErrorMessage = nil
                switch tier {
                case .hourly:
                    self.lastHourlyBackupDate = res.createdAt
                    self.lastHourlyRunDate = res.createdAt
                case .tenMinute:
                    self.lastTenMinuteBackupDate = res.createdAt
                    self.lastTenMinuteRunDate = res.createdAt
                case .manual:
                    break
                }
            } catch {
                if showFeedbackToast {
                    self.isPerformingBackupOrRestore = false
                    self.showToast("Backup failed: \(error.localizedDescription)")
                }
                self.lastBackupErrorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Settings Maintenance & Preference Actions

    public func removeCustomPublishICCProfile(_ option: PublishICCProfileOption) {
        customPublishICCProfiles.removeAll { $0.id == option.id }
        if selectedPublishICCProfile.id == option.id {
            selectedPublishICCProfile = .none
        }
        showToast("Removed custom ICC profile '\(option.displayName)'.")
    }

    public func resetStoryZoomDefaults() {
        storyBeatThumbnailSize = 160.0
        storyDrawerThumbnailSize = 96.0
        showToast("Reset Story Beat & Drawer zoom sizes to defaults.")
    }

    public func refreshStorageMaintenanceStats() {
        let repo = repository
        Task {
            let result = await Task.detached(priority: .utility) {
                (
                    ThumbnailCache.shared.computeDiskStats(),
                    repo.databaseStorageStats()
                )
            }.value
            self.thumbnailCacheStats = result.0
            self.databaseStorageStats = result.1
        }
    }

    public func clearThumbnailCache() {
        let repo = repository
        Task {
            let cleared = await Task.detached(priority: .userInitiated) {
                ThumbnailCache.shared.clearAll()
            }.value
            let updatedCache = ThumbnailCache.shared.computeDiskStats()
            let updatedDb = repo.databaseStorageStats()
            self.thumbnailCacheStats = updatedCache
            self.databaseStorageStats = updatedDb
            let freedText = OmniFormatters.fileBytes(cleared.totalBytes)
            self.showToast("Cleared \(cleared.thumbnailCount) cached thumbnail(s) (\(freedText) freed).")
        }
    }

    public func optimizeDatabaseNow() {
        guard !isOptimizingDatabase else { return }
        isOptimizingDatabase = true
        let repo = repository
        Task {
            do {
                let res = try await Task.detached(priority: .userInitiated) {
                    try repo.optimizeDatabase()
                }.value
                self.isOptimizingDatabase = false
                self.databaseStorageStats = repo.databaseStorageStats()
                let beforeStr = OmniFormatters.fileBytes(res.beforeBytes)
                let afterStr = OmniFormatters.fileBytes(res.afterBytes)
                self.showToast("Optimized database (\(beforeStr) → \(afterStr)).")
            } catch {
                self.isOptimizingDatabase = false
                self.showToast("Database optimization failed: \(error.localizedDescription)")
            }
        }
    }
}
