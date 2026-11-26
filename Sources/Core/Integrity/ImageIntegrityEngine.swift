import Foundation
import CryptoKit
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers
import zlib

public struct ImageIntegrityEngine: Sendable {

    public struct PixelFingerprint: Sendable {
        public let pixelHash: String
        public let dhash: UInt64
        public let width: Int
        public let height: Int
        public let fileSize: Int64
    }

    public struct ExtractedMetadata: Sendable {
        public var prompt: String?
        public var negativePrompt: String?
        public var modelName: String?
        public var seed: String?
        public var sourceTool: String
        public var embeddedMeta: EmbeddedOmniVaultMetadata?
    }

    private static let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    private static let omniChunkKeyword = "omnivaultx"
    private static let jpegOmniPrefix = "omnivaultx:"

    // MARK: - SHA-256 & Pixel Fingerprints

    public static func computeFileSHA256(url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        let bufferSize = 1024 * 1024
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: bufferSize)
            if !chunk.isEmpty {
                hasher.update(data: chunk)
                return true
            }
            return false
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func computePixelFingerprint(url: URL) -> PixelFingerprint {
        let attrs = (try? FileManager.default.attributesOfItem(atPath: url.path)) ?? [:]
        let fileSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0

        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return PixelFingerprint(pixelHash: "0x0:unknown", dhash: 0, width: 0, height: 0, fileSize: fileSize)
        }

        var width = 0
        var height = 0
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        }

        // Compute normalized 128x128 RGB pixel hash (immune to lossless metadata edits & renames)
        let pixelHash: String
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 128
        ]
        if let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOpts as CFDictionary) {
            if width == 0 || height == 0 {
                width = cgThumb.width
                height = cgThumb.height
            }
            let dim = 128
            var rgba = [UInt8](repeating: 0, count: dim * dim * 4)
            let rgbSpace = CGColorSpaceCreateDeviceRGB()
            if let ctx = CGContext(
                data: &rgba,
                width: dim,
                height: dim,
                bitsPerComponent: 8,
                bytesPerRow: dim * 4,
                space: rgbSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) {
                ctx.interpolationQuality = .high
                ctx.draw(cgThumb, in: CGRect(x: 0, y: 0, width: dim, height: dim))
                let digest = SHA256.hash(data: Data(rgba))
                let hex = digest.map { String(format: "%02x", $0) }.joined()
                pixelHash = "\(width)x\(height):\(hex)"
            } else {
                pixelHash = "\(width)x\(height):nocontext"
            }
        } else {
            pixelHash = "\(width)x\(height):unreadable"
        }

        // Compute 64-bit dHash (9x8 grayscale gradient)
        let dhash = computeDHash(source: source)

        return PixelFingerprint(
            pixelHash: pixelHash,
            dhash: dhash,
            width: width,
            height: height,
            fileSize: fileSize
        )
    }

    private static func computeDHash(source: CGImageSource) -> UInt64 {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 16
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return 0 }

        let w = 9
        let h = 8
        var gray = [UInt8](repeating: 0, count: w * h)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(
            data: &gray,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return 0
        }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        var hash: UInt64 = 0
        var bit = 0
        for y in 0..<h {
            for x in 0..<8 {
                if gray[y * w + x] > gray[y * w + x + 1] {
                    hash |= (1 << (63 - bit))
                }
                bit += 1
            }
        }
        return hash
    }

    // MARK: - Metadata Extraction (PNG Chunks + ImageIO + OmniVaultX Payload)

    public static func extractMetadata(from url: URL) -> ExtractedMetadata {
        let ext = url.pathExtension.lowercased()
        var embeddedMeta: EmbeddedOmniVaultMetadata? = nil
        var rawCandidates: [(key: String, text: String)] = []

        if ext == "png", let pngChunks = readPNGTextChunks(url: url) {
            if let omniJSON = pngChunks[omniChunkKeyword],
               let data = omniJSON.data(using: .utf8) {
                embeddedMeta = try? JSONDecoder().decode(EmbeddedOmniVaultMetadata.self, from: data)
            }
            for key in ["parameters", "prompt", "workflow", "Comment", "Description", "generation_data"] {
                if let val = pngChunks[key], !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    rawCandidates.append((key, val))
                }
            }
        }

        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] {
            if embeddedMeta == nil,
               let iptc = props[kCGImagePropertyIPTCDictionary as String] as? [String: Any],
               let instructions = iptc[kCGImagePropertyIPTCSpecialInstructions as String] as? String,
               instructions.hasPrefix(jpegOmniPrefix) {
                let jsonText = String(instructions.dropFirst(jpegOmniPrefix.count))
                if let data = jsonText.data(using: .utf8) {
                    embeddedMeta = try? JSONDecoder().decode(EmbeddedOmniVaultMetadata.self, from: data)
                }
            }

            if embeddedMeta == nil,
               let cgMeta = CGImageSourceCopyMetadataAtIndex(source, 0, nil) {
                let candidateInstructions =
                    (CGImageMetadataCopyStringValueWithPath(cgMeta, nil, "photoshop:Instructions" as CFString) as String?)
                    ?? (CGImageMetadataCopyTagMatchingImageProperty(
                        cgMeta,
                        kCGImagePropertyIPTCDictionary,
                        kCGImagePropertyIPTCSpecialInstructions
                    ).flatMap { CGImageMetadataTagCopyValue($0) as? String })
                if let instructions = candidateInstructions, instructions.hasPrefix(jpegOmniPrefix) {
                    let jsonText = String(instructions.dropFirst(jpegOmniPrefix.count))
                    if let data = jsonText.data(using: .utf8) {
                        embeddedMeta = try? JSONDecoder().decode(EmbeddedOmniVaultMetadata.self, from: data)
                    }
                }
            }

            if let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any],
               let uc = exif[kCGImagePropertyExifUserComment as String] {
                let cleaned = cleanExifPrefix("\(uc)")
                if !cleaned.isEmpty {
                    rawCandidates.append(("UserComment", cleaned))
                }
            }

            if let tiff = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any],
               let desc = tiff[kCGImagePropertyTIFFImageDescription as String] {
                let cleaned = cleanExifPrefix("\(desc)")
                if !cleaned.isEmpty {
                    rawCandidates.append(("ImageDescription", cleaned))
                }
            }

            if let iptc = props[kCGImagePropertyIPTCDictionary as String] as? [String: Any],
               let cap = iptc[kCGImagePropertyIPTCCaptionAbstract as String] {
                let cleaned = cleanExifPrefix("\(cap)")
                if !cleaned.isEmpty {
                    rawCandidates.append(("CaptionAbstract", cleaned))
                }
            }
        }

        for candidate in rawCandidates {
            if let parsed = parsePromptPayload(raw: candidate.text, keyHint: candidate.key) {
                return ExtractedMetadata(
                    prompt: parsed.prompt,
                    negativePrompt: parsed.negativePrompt,
                    modelName: parsed.modelName,
                    seed: parsed.seed,
                    sourceTool: parsed.sourceTool,
                    embeddedMeta: embeddedMeta
                )
            }
        }

        return ExtractedMetadata(
            prompt: nil,
            negativePrompt: nil,
            modelName: nil,
            seed: nil,
            sourceTool: "Manual",
            embeddedMeta: embeddedMeta
        )
    }

    // MARK: - Lossless Metadata Embedding (PNG iTXt + JPEG IPTC)

    public static func embedMetadata(into fileURL: URL, payload: EmbeddedOmniVaultMetadata) -> Bool {
        let ext = fileURL.pathExtension.lowercased()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let jsonData = try? encoder.encode(payload),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return false
        }

        if ext == "png" {
            return embedPNGChunk(fileURL: fileURL, keyword: omniChunkKeyword, utf8Data: jsonData)
        } else if ext == "jpg" || ext == "jpeg" {
            return embedJPEGIPTC(fileURL: fileURL, payload: payload, jsonString: jsonString)
        }
        return false
    }

    public static func formatParametersBlock(
        prompt: String?,
        negativePrompt: String?,
        modelName: String?,
        seed: String?
    ) -> String {
        let p = (prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let n = (negativePrompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let m = (modelName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let s = (seed ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        var lines: [String] = []
        if !p.isEmpty { lines.append(p) }
        if !n.isEmpty { lines.append("Negative prompt: \(n)") }

        var paramParts: [String] = []
        if !m.isEmpty { paramParts.append("Model: \(m)") }
        if !s.isEmpty { paramParts.append("Seed: \(s)") }
        if !paramParts.isEmpty {
            lines.append(paramParts.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }

    public static func embedPromptMetadata(
        into fileURL: URL,
        prompt: String?,
        negativePrompt: String?,
        modelName: String?,
        seed: String?
    ) -> Bool {
        let text = formatParametersBlock(prompt: prompt, negativePrompt: negativePrompt, modelName: modelName, seed: seed)
        guard !text.isEmpty else { return true }

        let ext = fileURL.pathExtension.lowercased()
        if ext == "png" {
            return embedPNGChunk(fileURL: fileURL, keyword: "parameters", utf8Data: Data(text.utf8))
        } else if ext == "jpg" || ext == "jpeg" {
            return embedJPEGUserComment(fileURL: fileURL, userComment: text)
        }
        return false
    }

    private static func embedPNGChunk(fileURL: URL, keyword: String, utf8Data: Data) -> Bool {
        guard let pngData = try? Data(contentsOf: fileURL),
              pngData.count > 33,
              Array(pngData.prefix(8)) == pngSignature else {
            return false
        }

        struct PNGChunk {
            let type: String
            let rawChunkBytes: Data
            let keyword: String?
        }

        var chunks: [PNGChunk] = []
        var offset = 8
        while offset + 8 <= pngData.count {
            let length = (Int(pngData[offset]) << 24)
                | (Int(pngData[offset + 1]) << 16)
                | (Int(pngData[offset + 2]) << 8)
                | Int(pngData[offset + 3])
            if length < 0 || length > 128_000_000 { return false }
            let totalChunkLen = 12 + length
            guard offset + totalChunkLen <= pngData.count else { return false }

            let typeBytes = pngData[(offset + 4)..<(offset + 8)]
            let typeStr = String(bytes: typeBytes, encoding: .ascii) ?? ""
            let dataStart = offset + 8
            let dataEnd = dataStart + length
            let chunkData = pngData[dataStart..<dataEnd]

            var extractedKeyword: String? = nil
            if typeStr == "tEXt" || typeStr == "iTXt" {
                if let nullIdx = chunkData.firstIndex(of: 0) {
                    extractedKeyword = String(data: chunkData[chunkData.startIndex..<nullIdx], encoding: .utf8)
                        ?? String(data: chunkData[chunkData.startIndex..<nullIdx], encoding: .isoLatin1)
                }
            }

            let rawBytes = pngData[offset..<(offset + totalChunkLen)]
            chunks.append(PNGChunk(type: typeStr, rawChunkBytes: rawBytes, keyword: extractedKeyword))
            offset += totalChunkLen
            if typeStr == "IEND" { break }
        }

        guard let firstChunk = chunks.first, firstChunk.type == "IHDR" else {
            return false
        }

        // Build iTXt chunk: keyword\0 + compressionFlag(0) + compressionMethod(0) + langTag\0 + transKey\0 + utf8
        var payload = Data()
        payload.append(contentsOf: keyword.utf8)
        payload.append(0x00) // null terminator after keyword
        payload.append(0x00) // compression flag (uncompressed)
        payload.append(0x00) // compression method
        payload.append(0x00) // empty language tag
        payload.append(0x00) // empty translated keyword
        payload.append(utf8Data)

        var typeAndData = Data("iTXt".utf8)
        typeAndData.append(payload)

        let lenBE = UInt32(payload.count).bigEndian
        let crcValue: UInt32 = typeAndData.withUnsafeBytes { buf in
            let ptr = buf.bindMemory(to: Bytef.self).baseAddress
            return UInt32(zlib.crc32(0, ptr, uInt(buf.count)))
        }
        let crcBE = crcValue.bigEndian

        var newChunkBytes = Data()
        withUnsafeBytes(of: lenBE) { newChunkBytes.append(contentsOf: $0) }
        newChunkBytes.append(typeAndData)
        withUnsafeBytes(of: crcBE) { newChunkBytes.append(contentsOf: $0) }

        var output = Data(pngSignature)
        output.append(firstChunk.rawChunkBytes)
        output.append(newChunkBytes)

        for chunk in chunks.dropFirst() {
            if (chunk.type == "iTXt" || chunk.type == "tEXt") && chunk.keyword == keyword {
                continue
            }
            output.append(chunk.rawChunkBytes)
        }

        do {
            try output.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func embedJPEGIPTC(fileURL: URL, payload: EmbeddedOmniVaultMetadata, jsonString: String) -> Bool {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return false }

        let sourceMeta = CGImageSourceCopyMetadataAtIndex(source, 0, nil)
        let mutableMeta = sourceMeta.flatMap { CGImageMetadataCreateMutableCopy($0) } ?? CGImageMetadataCreateMutable()

        var keywords: [String] = []
        if let charName = payload.character, !charName.isEmpty {
            keywords.append(charName)
        }
        for tag in payload.tags where !tag.isEmpty && !keywords.contains(tag) {
            keywords.append(tag)
        }

        if !keywords.isEmpty {
            _ = CGImageMetadataSetValueMatchingImageProperty(
                mutableMeta,
                kCGImagePropertyIPTCDictionary,
                kCGImagePropertyIPTCKeywords,
                keywords as CFArray
            )
        }

        let instructions = "\(jpegOmniPrefix)\(jsonString)"
        if !CGImageMetadataSetValueMatchingImageProperty(
            mutableMeta,
            kCGImagePropertyIPTCDictionary,
            kCGImagePropertyIPTCSpecialInstructions,
            instructions as CFString
        ) {
            _ = CGImageMetadataSetValueWithPath(
                mutableMeta,
                nil,
                "photoshop:Instructions" as CFString,
                instructions as CFString
            )
        }

        return writeJPEGMetadata(source: source, mutableMeta: mutableMeta, to: fileURL)
    }

    private static func embedJPEGUserComment(fileURL: URL, userComment: String) -> Bool {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return false }
        let sourceMeta = CGImageSourceCopyMetadataAtIndex(source, 0, nil)
        let mutableMeta = sourceMeta.flatMap { CGImageMetadataCreateMutableCopy($0) } ?? CGImageMetadataCreateMutable()

        if !CGImageMetadataSetValueMatchingImageProperty(
            mutableMeta,
            kCGImagePropertyExifDictionary,
            kCGImagePropertyExifUserComment,
            userComment as CFString
        ) {
            _ = CGImageMetadataSetValueWithPath(
                mutableMeta,
                nil,
                "exif:UserComment" as CFString,
                userComment as CFString
            )
        }

        return writeJPEGMetadata(source: source, mutableMeta: mutableMeta, to: fileURL)
    }

    private static func writeJPEGMetadata(
        source: CGImageSource,
        mutableMeta: CGMutableImageMetadata,
        to fileURL: URL
    ) -> Bool {
        let uti = CGImageSourceGetType(source) ?? (UTType.jpeg.identifier as CFString)
        let tempURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString)_tmp.jpg")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        guard let dest = CGImageDestinationCreateWithURL(tempURL as CFURL, uti, 1, nil) else {
            return false
        }

        let copyOptions: [CFString: Any] = [
            kCGImageDestinationMetadata: mutableMeta,
            kCGImageDestinationMergeMetadata: true
        ]

        var cfError: Unmanaged<CFError>?
        let success = CGImageDestinationCopyImageSource(dest, source, copyOptions as CFDictionary, &cfError)
        guard success else { return false }

        do {
            _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: tempURL)
            return true
        } catch {
            return false
        }
    }

    // MARK: - PNG Chunk Reader

    private static func readPNGTextChunks(url: URL) -> [String: String]? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        guard let data = try? handle.read(upToCount: 4 * 1024 * 1024),
              data.count > 8,
              Array(data[0..<8]) == pngSignature else {
            return nil
        }

        var chunks: [String: String] = [:]
        var offset = 8
        while offset + 8 <= data.count {
            let length = (Int(data[offset]) << 24)
                | (Int(data[offset + 1]) << 16)
                | (Int(data[offset + 2]) << 8)
                | Int(data[offset + 3])
            if length < 0 || length > 32_000_000 { break }
            let typeStr = String(bytes: data[(offset + 4)..<(offset + 8)], encoding: .ascii) ?? ""
            let dataStart = offset + 8
            let dataEnd = dataStart + length
            guard dataEnd + 4 <= data.count else { break }

            let chunkData = data[dataStart..<dataEnd]
            if typeStr == "IDAT" {
                break
            } else if typeStr == "tEXt" {
                if let nullIdx = chunkData.firstIndex(of: 0) {
                    let key = String(data: chunkData[chunkData.startIndex..<nullIdx], encoding: .utf8)
                        ?? String(data: chunkData[chunkData.startIndex..<nullIdx], encoding: .isoLatin1)
                    let val = String(data: chunkData[chunkData.index(after: nullIdx)..<chunkData.endIndex], encoding: .utf8)
                        ?? String(data: chunkData[chunkData.index(after: nullIdx)..<chunkData.endIndex], encoding: .isoLatin1)
                    if let key, let val {
                        chunks[key] = val
                    }
                }
            } else if typeStr == "iTXt" {
                if let nullIdx = chunkData.firstIndex(of: 0),
                   let key = String(data: chunkData[chunkData.startIndex..<nullIdx], encoding: .utf8) {
                    let afterKey = chunkData.index(after: nullIdx)
                    if chunkData.distance(from: afterKey, to: chunkData.endIndex) >= 2 {
                        let compressionFlag = chunkData[afterKey]
                        if compressionFlag == 0 {
                            let langStart = chunkData.index(afterKey, offsetBy: 2)
                            if langStart < chunkData.endIndex,
                               let langNull = chunkData[langStart...].firstIndex(of: 0) {
                                let transStart = chunkData.index(after: langNull)
                                if transStart < chunkData.endIndex,
                                   let transNull = chunkData[transStart...].firstIndex(of: 0) {
                                    let textStart = chunkData.index(after: transNull)
                                    if let val = String(data: chunkData[textStart..<chunkData.endIndex], encoding: .utf8) {
                                        chunks[key] = val
                                    }
                                }
                            }
                        }
                    }
                }
            }

            offset = dataEnd + 4
        }

        return chunks
    }

    // MARK: - Prompt Parsing Helpers

    private struct ParsedPrompt {
        let prompt: String
        let negativePrompt: String?
        let modelName: String?
        let seed: String?
        let sourceTool: String
    }

    private static func cleanExifPrefix(_ raw: String) -> String {
        var s = raw
        if s.hasPrefix("UNICODE\0\0") { s = String(s.dropFirst(9)) }
        else if s.hasPrefix("UNICODE") { s = String(s.dropFirst(7)) }
        else if s.hasPrefix("ASCII\0\0\0") { s = String(s.dropFirst(8)) }
        else if s.hasPrefix("ASCII") { s = String(s.dropFirst(5)) }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parsePromptPayload(raw: String, keyHint: String) -> ParsedPrompt? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // ComfyUI JSON graph
        if trimmed.hasPrefix("{"),
           let data = trimmed.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            var texts: [String] = []
            var seed: String? = nil
            var model: String? = nil

            func scanDict(_ dict: [String: Any]) {
                if let inputs = dict["inputs"] as? [String: Any] {
                    if let txt = inputs["text"] as? String, !txt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        texts.append(txt.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    if seed == nil, let s = inputs["seed"] {
                        seed = "\(s)"
                    }
                    if model == nil, let m = inputs["ckpt_name"] as? String {
                        model = m
                    }
                }
                for (_, val) in dict {
                    if let nested = val as? [String: Any] {
                        scanDict(nested)
                    }
                }
            }
            scanDict(obj)

            let uniqueTexts = Array(NSOrderedSet(array: texts)) as? [String] ?? texts
            let sorted = uniqueTexts.sorted { $0.count > $1.count }
            if let primary = sorted.first {
                return ParsedPrompt(
                    prompt: primary,
                    negativePrompt: sorted.count > 1 ? sorted[1] : nil,
                    modelName: model,
                    seed: seed,
                    sourceTool: "ComfyUI"
                )
            }
            return ParsedPrompt(
                prompt: trimmed,
                negativePrompt: nil,
                modelName: model,
                seed: seed,
                sourceTool: "ComfyUI"
            )
        }

        // Automatic1111 / Forge block
        if trimmed.contains("Negative prompt:")
            || trimmed.contains("Steps:")
            || (trimmed.contains("Model:") && trimmed.contains("Seed:"))
            || keyHint == "parameters" {
            let lines = trimmed.components(separatedBy: .newlines)
            var positiveLines: [String] = []
            var negativeLines: [String] = []
            var paramsLine: String? = nil
            var inNeg = false

            for line in lines {
                if line.hasPrefix("Negative prompt:") {
                    inNeg = true
                    let rest = line.replacingOccurrences(of: "Negative prompt:", with: "").trimmingCharacters(in: .whitespaces)
                    if !rest.isEmpty { negativeLines.append(rest) }
                } else if (line.contains("Steps:") && (line.contains("Sampler:") || line.contains("Seed:")))
                    || line.hasPrefix("Model:")
                    || line.hasPrefix("Seed:") {
                    inNeg = false
                    paramsLine = line
                } else if inNeg {
                    negativeLines.append(line)
                } else {
                    positiveLines.append(line)
                }
            }

            var seed: String? = nil
            var model: String? = nil
            if let pLine = paramsLine {
                for part in pLine.components(separatedBy: ",") {
                    let kv = part.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                    if kv.count == 2 {
                        if kv[0].caseInsensitiveCompare("Seed") == .orderedSame { seed = kv[1] }
                        if kv[0].caseInsensitiveCompare("Model") == .orderedSame { model = kv[1] }
                    }
                }
            }

            let pos = positiveLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            let neg = negativeLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return ParsedPrompt(
                prompt: pos.isEmpty ? trimmed : pos,
                negativePrompt: neg.isEmpty ? nil : neg,
                modelName: model,
                seed: seed,
                sourceTool: "WebUI"
            )
        }

        return ParsedPrompt(
            prompt: trimmed,
            negativePrompt: nil,
            modelName: nil,
            seed: nil,
            sourceTool: "Metadata"
        )
    }

    // MARK: - Clean Naming & Slugify

    public static func slugify(_ raw: String) -> String {
        let umlauts = raw
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "Ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "Ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "Ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
            .lowercased()

        var out = ""
        var lastWasDash = false
        for scalar in umlauts.unicodeScalars {
            if (scalar.value >= 97 && scalar.value <= 122) || (scalar.value >= 48 && scalar.value <= 57) {
                out.append(Character(scalar))
                lastWasDash = false
            } else if !lastWasDash && !out.isEmpty {
                out.append("-")
                lastWasDash = true
            }
        }
        while out.hasSuffix("-") {
            out.removeLast()
        }
        return out
    }

    public static func buildCleanFilename(characterName: String?, tags: [String], shortId: String, ext: String) -> String {
        var parts: [String] = []
        if let charName = characterName {
            let slug = slugify(charName)
            if !slug.isEmpty { parts.append(slug) }
        }

        var tagSlugs: [String] = []
        for tag in tags.sorted() {
            let slug = slugify(tag)
            if !slug.isEmpty && !tagSlugs.contains(slug) {
                tagSlugs.append(slug)
            }
            if tagSlugs.count >= 3 { break }
        }
        parts.append(contentsOf: tagSlugs)

        let cleanShort = shortId.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if parts.isEmpty {
            parts.append("asset")
        }
        parts.append(cleanShort.isEmpty ? String(UUID().uuidString.prefix(4)).lowercased() : cleanShort)

        let cleanExt = ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let finalExt = cleanExt.isEmpty ? "png" : cleanExt
        return "\(parts.joined(separator: "_")).\(finalExt)"
    }

    public static func renderBatchFilename(
        pattern: String,
        characterName: String?,
        tags: [String],
        shortId: String,
        originalFilename: String,
        sequenceIndex: Int,
        sequencePadding: Int = 2,
        ext: String
    ) -> String {
        let charSlug = characterName.map { slugify($0) } ?? ""

        var tagSlugs: [String] = []
        for tag in tags.sorted() {
            let slug = slugify(tag)
            if !slug.isEmpty && !tagSlugs.contains(slug) {
                tagSlugs.append(slug)
            }
            if tagSlugs.count >= 3 { break }
        }
        let tagsToken = tagSlugs.joined(separator: "_")

        let pad = max(1, min(6, sequencePadding))
        let seqToken = String(format: "%0\(pad)d", max(0, sequenceIndex))
        let cleanShort = shortId.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let shortToken = cleanShort.isEmpty ? String(UUID().uuidString.prefix(4)).lowercased() : slugify(cleanShort)
        let origBase = (originalFilename as NSString).deletingPathExtension
        let origToken = slugify(origBase)

        var rendered = pattern
        let replacements: [(token: String, value: String)] = [
            ("{character}", charSlug),
            ("{tags}", tagsToken),
            ("{seq}", seqToken),
            ("{shortId}", shortToken),
            ("{orig}", origToken)
        ]
        for pair in replacements {
            rendered = rendered.replacingOccurrences(
                of: pair.token,
                with: pair.value,
                options: [.caseInsensitive]
            )
        }

        rendered = rendered
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: #"_{2,}"#, with: "_", options: .regularExpression)
            .replacingOccurrences(of: #"^[_-]+|[_-]+$"#, with: "", options: .regularExpression)

        if rendered.isEmpty {
            rendered = "asset_\(shortToken)"
        }

        let cleanExt = ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let finalExt = cleanExt.isEmpty ? "png" : cleanExt
        return "\(rendered).\(finalExt)"
    }
}
