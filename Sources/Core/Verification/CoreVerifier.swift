import Foundation
import AppKit
import ImageIO
import UniformTypeIdentifiers
import PDFKit
import zlib

public struct CoreVerifier {
    public enum VerificationError: LocalizedError {
        case failed(String)
        public var errorDescription: String? {
            switch self {
            case .failed(let msg): return msg
            }
        }
    }

    public static func run() async throws {
        print("=== OmniVaultX Core Verification Suite ===")
        let tempRoot = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("omnivaultx_verify_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let dbURL = tempRoot.appendingPathComponent("verify.sqlite")
        let repo = try VaultRepository(databasePath: dbURL.path)

        // 1. Project, Character, and Ordered 526-Tag Taxonomy CRUD
        let projects = try repo.fetchProjects()
        guard !projects.isEmpty else {
            throw VerificationError.failed("Starter project missing")
        }
        let lilith = try repo.createCharacter(name: "Lilith", species: "Demon", role: "Lead")
        _ = try repo.ensureTag(name: "Büro", category: "context")
        let tags = try repo.fetchTags()
        let canonicalCount = TagTaxonomy.allCanonicalTags.count
        let uniqueCanonicalCount = Set(TagTaxonomy.allCanonicalTags.map { $0.name.lowercased() }).count
        guard TagTaxonomy.categories.count == 14,
              canonicalCount == 616,
              tags.count >= uniqueCanonicalCount + 1,
              tags.contains(where: { $0.name == "castle" && $0.category == "context" }),
              tags.contains(where: { $0.name == "burger" && $0.category == "objects" }),
              tags.contains(where: { $0.name == "machine" && $0.category == "objects" }),
              tags.contains(where: { $0.name == "tubes" && $0.category == "objects" }),
              tags.contains(where: { $0.name == "cables" && $0.category == "objects" }),
              tags.contains(where: { $0.name == "bench" && $0.category == "objects" }),
              tags.contains(where: { $0.name == "low angle" && $0.category == "camera_angle" }),
              tags.contains(where: { $0.name == "close-up" && $0.category == "camera" }),
              tags.contains(where: { $0.name == "splash page" && $0.category == "format" }),
              tags.contains(where: { $0.name == "full page" && $0.category == "format" }),
              tags.contains(where: { $0.name == "Büro" && $0.category == "context" }) else {
            throw VerificationError.failed("14-category taxonomy check failed (cats=\(TagTaxonomy.categories.count), canonical=\(canonicalCount), unique=\(uniqueCanonicalCount), db=\(tags.count))")
        }
        print("[PASS] 1. SQLite Project, Character & \(uniqueCanonicalCount)-Unique/\(canonicalCount)-Entry Ordered 14-Category Taxonomy CRUD")

        // 2. Lossless PNG iTXt embedding + preserving existing AI prompt chunk
        let pngURL = tempRoot.appendingPathComponent("sample.png")
        try createTestPNG(at: pngURL, keyword: "prompt", value: "demon girl in industrial office, red lighting")
        let pngOrigSha = try ImageIntegrityEngine.computeFileSHA256(url: pngURL)
        let pngFP = ImageIntegrityEngine.computePixelFingerprint(url: pngURL)

        let pngAssetId = UUID().uuidString
        let pngShortId = String(pngAssetId.prefix(4)).lowercased()
        let pngPayload = EmbeddedOmniVaultMetadata(
            id: pngAssetId,
            character: lilith.name,
            tags: ["Büro", "Kaserne"],
            pixelHash: pngFP.pixelHash
        )
        guard ImageIntegrityEngine.embedMetadata(into: pngURL, payload: pngPayload) else {
            throw VerificationError.failed("PNG iTXt embed failed")
        }
        let pngExtracted = ImageIntegrityEngine.extractMetadata(from: pngURL)
        guard pngExtracted.embeddedMeta == pngPayload,
              pngExtracted.prompt == "demon girl in industrial office, red lighting" else {
            throw VerificationError.failed("PNG readback mismatch: prompt=\(pngExtracted.prompt ?? "nil")")
        }
        print("[PASS] 2. Lossless PNG iTXt Embedding & Prompt Preservation")

        // 3. Lossless JPEG IPTC embedding + preserving existing EXIF UserComment
        let jpgURL = tempRoot.appendingPathComponent("sample.jpg")
        try createTestJPEG(at: jpgURL, userComment: "masterpiece, furry warrior in castle, Steps: 28, Seed: 4242")
        let jpgFP = ImageIntegrityEngine.computePixelFingerprint(url: jpgURL)
        let jpgAssetId = UUID().uuidString
        let jpgPayload = EmbeddedOmniVaultMetadata(
            id: jpgAssetId,
            character: lilith.name,
            tags: ["Castle", "Burger"],
            pixelHash: jpgFP.pixelHash
        )
        guard ImageIntegrityEngine.embedMetadata(into: jpgURL, payload: jpgPayload) else {
            throw VerificationError.failed("JPEG IPTC embed failed")
        }
        let jpgExtracted = ImageIntegrityEngine.extractMetadata(from: jpgURL)
        guard jpgExtracted.embeddedMeta == jpgPayload,
              (jpgExtracted.prompt ?? "").contains("furry warrior in castle"),
              jpgExtracted.seed == "4242" else {
            throw VerificationError.failed("JPEG readback mismatch: prompt=\(jpgExtracted.prompt ?? "nil")")
        }
        print("[PASS] 3. Lossless JPEG IPTC Embedding & EXIF UserComment Preservation")

        // 4. 3-Layer Duplicate Recognition (original SHA, embedded ID, current SHA, pixel hash)
        let pngCurrentSha = try ImageIntegrityEngine.computeFileSHA256(url: pngURL)
        let pngCleanName = ImageIntegrityEngine.buildCleanFilename(
            characterName: lilith.name,
            tags: ["Burger", "Kaserne"],
            shortId: pngShortId,
            ext: "png"
        )
        let vaultPngURL = tempRoot.appendingPathComponent(pngCleanName)
        try FileManager.default.copyItem(at: pngURL, to: vaultPngURL)

        let storedAsset = VaultAsset(
            id: pngAssetId,
            shortId: pngShortId,
            filename: pngCleanName,
            filePath: vaultPngURL.path,
            originalFilename: "sample.png",
            originalSha256: pngOrigSha,
            currentSha256: pngCurrentSha,
            pixelHash: pngFP.pixelHash,
            dhash: pngFP.dhash,
            width: pngFP.width,
            height: pngFP.height,
            fileSize: pngFP.fileSize,
            fileExtension: "png",
            characterId: lilith.id,
            projectId: projects[0].id,
            prompt: pngExtracted.prompt,
            sourceTool: pngExtracted.sourceTool,
            tags: ["Büro", "Kaserne"]
        )
        try repo.insertAsset(storedAsset)

        // Check by original pre-embed SHA
        let hitByOrigSha = try repo.findExistingAsset(embeddedId: nil, sha256: pngOrigSha, pixelHash: "")
        // Check renamed copy by embedded ID
        let hitById = try repo.findExistingAsset(embeddedId: pngAssetId, sha256: "other", pixelHash: "")
        // Check stripped copy by pixel hash only
        let hitByPixel = try repo.findExistingAsset(embeddedId: nil, sha256: "other", pixelHash: pngFP.pixelHash)

        guard hitByOrigSha?.id == pngAssetId,
              hitById?.id == pngAssetId,
              hitByPixel?.id == pngAssetId else {
            throw VerificationError.failed("3-layer duplicate detection failed")
        }
        print("[PASS] 4. 3-Layer Duplicate Detection (Original SHA + Embedded ID + Pixel Hash)")

        // 5. Clean filename generation & German umlaut handling
        let umlautName = ImageIntegrityEngine.buildCleanFilename(
            characterName: lilith.name,
            tags: ["Büro", "Kaserne"],
            shortId: "a7f3",
            ext: "png"
        )
        guard pngCleanName == "lilith_burger_kaserne_\(pngShortId).png",
              umlautName == "lilith_buero_kaserne_a7f3.png" else {
            throw VerificationError.failed("Filename builder mismatch: \(pngCleanName) / \(umlautName)")
        }
        print("[PASS] 5. Clean Filename Generation & Umlaut Slugification")

        // 6. Single-Select mutual exclusivity vs Multi-Select coexistence
        let afterStanding = try repo.toggleTagOnAsset(assetId: pngAssetId, tagName: "standing")
        let afterSitting = try repo.toggleTagOnAsset(assetId: pngAssetId, tagName: "sitting")
        let afterCastle = try repo.toggleTagOnAsset(assetId: pngAssetId, tagName: "castle")
        let afterNight = try repo.toggleTagOnAsset(assetId: pngAssetId, tagName: "night")
        guard afterStanding.contains("standing"),
              afterSitting.contains("sitting") && !afterSitting.contains("standing"),
              afterCastle.contains("castle"),
              afterNight.contains("castle") && afterNight.contains("night") && afterNight.contains("sitting") else {
            throw VerificationError.failed("Tag exclusivity check failed: \(afterNight)")
        }
        print("[PASS] 6. Single-Select Mutual Exclusivity & Multi-Select Tag Coexistence")

        // 7. Story Templates parsing & chapter/beat instantiation
        let builtInTemplates = StoryTemplateCatalog.builtInTemplates()
        guard builtInTemplates.count >= 6,
              let comedyTemplate = builtInTemplates.first(where: { $0.id == "industrial-fetish-bureaucratic-comedy" }) ?? builtInTemplates.first else {
            throw VerificationError.failed("Story templates catalog incomplete: count=\(builtInTemplates.count)")
        }
        try repo.applyStoryTemplate(comedyTemplate, toProjectId: projects[0].id)
        let chapters = try repo.fetchChapters(projectId: projects[0].id)
        let beats = try repo.fetchBeats(projectId: projects[0].id)
        guard chapters.count == comedyTemplate.sections.count,
              beats.count >= chapters.count else {
            throw VerificationError.failed("Template instantiation failed: chapters=\(chapters.count), beats=\(beats.count)")
        }
        print("[PASS] 7. Story Template Loading (\(comedyTemplate.template.name)) & Chapters/Beats Creation")

        // 8. Duplicate-aware Story placement, move conflict resolution & reordering
        let beat1 = beats[0]
        let beat2 = beats[1]
        let p1 = try repo.addPlacement(beatId: beat1.id, assetId: pngAssetId)
        let assetsAfterPlace = try repo.fetchAssets()
        let conflictsBeforeMove = try repo.placementLocations(forAssetId: pngAssetId, inProjectId: projects[0].id)
        guard assetsAfterPlace.first(where: { $0.id == pngAssetId })?.isInStory == true,
              conflictsBeforeMove.count == 1,
              conflictsBeforeMove[0].beatId == beat1.id else {
            throw VerificationError.failed("Story placement / conflict detection failed")
        }

        try repo.movePlacementsForAsset(assetId: pngAssetId, projectId: projects[0].id, toBeatId: beat2.id)
        let placementsAfterMove = try repo.fetchPlacements(projectId: projects[0].id)
        guard !placementsAfterMove.contains(where: { $0.id == p1.id }),
              placementsAfterMove.filter({ $0.beatId == beat2.id && $0.assetId == pngAssetId }).count == 1 else {
            throw VerificationError.failed("Move placement conflict resolution failed")
        }
        let pExtra = try repo.addPlacement(beatId: beat2.id, assetId: pngAssetId)
        if let movedPlacement = placementsAfterMove.first(where: { $0.beatId == beat2.id }) {
            try repo.reorderPlacements(beatId: beat2.id, orderedIds: [pExtra.id, movedPlacement.id])
        }
        let reordered = try repo.fetchPlacements(projectId: projects[0].id).filter { $0.beatId == beat2.id }
        guard reordered.first?.id == pExtra.id else {
            throw VerificationError.failed("Placement reorder failed")
        }
        try repo.removePlacement(id: pExtra.id)

        let ch1OrderOrig = beats.filter { $0.chapterId == chapters[0].id }
        if ch1OrderOrig.count >= 2 {
            let swappedIds = [ch1OrderOrig[1].id, ch1OrderOrig[0].id] + ch1OrderOrig.dropFirst(2).map(\.id)
            try repo.reorderBeats(chapterId: chapters[0].id, orderedIds: swappedIds)
            let beatsAfterSwap = try repo.fetchBeats(projectId: projects[0].id).filter { $0.chapterId == chapters[0].id }
            guard beatsAfterSwap.first?.id == ch1OrderOrig[1].id else {
                throw VerificationError.failed("Beat reorder failed")
            }
            try repo.reorderBeats(chapterId: chapters[0].id, orderedIds: ch1OrderOrig.map(\.id))
        }
        print("[PASS] 8. Duplicate-Aware Story Placement, Conflict Move & Reorder")

        // 9. Affinity Chapter Folder Sync & stale cleanup
        let affinityRoot = tempRoot.appendingPathComponent("AffinityOut", isDirectory: true)
        let ch1 = chapters[0]
        let ch1Beats = beats.filter { $0.chapterId == ch1.id }
        let ch1Placements = Dictionary(grouping: try repo.fetchPlacements(projectId: projects[0].id), by: \.beatId)
        let assetsById = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets()).map { ($0.id, $0) })

        let syncRes1 = try AffinitySyncEngine.syncChapter(
            exportRoot: affinityRoot,
            project: projects[0],
            chapter: ch1,
            chapterIndex: 0,
            beats: ch1Beats,
            placementsByBeat: ch1Placements,
            assetsById: assetsById
        )
        let syncedFiles1 = try FileManager.default.contentsOfDirectory(atPath: syncRes1.folderURL.path)
        guard syncRes1.syncedCount == 1,
              syncedFiles1.count == 1,
              FileManager.default.fileExists(atPath: vaultPngURL.path) else {
            throw VerificationError.failed("Affinity sync 1 failed: count=\(syncRes1.syncedCount)")
        }

        // Remove placement and re-sync -> chapter folder must clean stale image while Vault file remains intact
        if let remainingId = reordered.last?.id {
            try repo.removePlacement(id: remainingId)
        }
        let ch1PlacementsEmpty = Dictionary(grouping: try repo.fetchPlacements(projectId: projects[0].id), by: \.beatId)
        let syncRes2 = try AffinitySyncEngine.syncChapter(
            exportRoot: affinityRoot,
            project: projects[0],
            chapter: ch1,
            chapterIndex: 0,
            beats: ch1Beats,
            placementsByBeat: ch1PlacementsEmpty,
            assetsById: assetsById
        )
        let syncedFiles2 = try FileManager.default.contentsOfDirectory(atPath: syncRes2.folderURL.path)
        guard syncRes2.syncedCount == 0,
              syncedFiles2.isEmpty,
              FileManager.default.fileExists(atPath: vaultPngURL.path) else {
            throw VerificationError.failed("Affinity re-sync cleanup failed")
        }
        print("[PASS] 9. Affinity Chapter Folder Sync, Hardlink & Stale Cleanup")

        // 10. File-Signature-Aware Thumbnail Cache & Direct Vault Edit Re-Sync
        let thumbDir = tempRoot.appendingPathComponent("Thumbs", isDirectory: true)
        let testThumbCache = ThumbnailCache(cacheDirectory: thumbDir)
        guard let initialThumb = await testThumbCache.thumbnail(forKey: pngAssetId, fileURL: vaultPngURL, maxPixelSize: 200),
              initialThumb.size.width > 0,
              testThumbCache.cachedImage(forKey: pngAssetId, fileURL: vaultPngURL) != nil else {
            throw VerificationError.failed("Initial thumbnail caching check failed")
        }

        // Simulate Affinity overwriting Vault file with different dimensions and stripped metadata
        try writePlainPNG(at: vaultPngURL, width: 96, height: 64)
        guard testThumbCache.cachedImage(forKey: pngAssetId, fileURL: vaultPngURL) == nil else {
            throw VerificationError.failed("Stale thumbnail cache was not invalidated by file signature change")
        }
        guard let updatedThumb = await testThumbCache.thumbnail(forKey: pngAssetId, fileURL: vaultPngURL, maxPixelSize: 200),
              updatedThumb.size.width > updatedThumb.size.height else {
            throw VerificationError.failed("Updated thumbnail dimensions mismatch after overwrite")
        }

        let fp96 = ImageIntegrityEngine.computePixelFingerprint(url: vaultPngURL)
        let reembed96 = EmbeddedOmniVaultMetadata(
            id: pngAssetId,
            character: lilith.name,
            tags: afterNight,
            pixelHash: fp96.pixelHash
        )
        _ = ImageIntegrityEngine.embedMetadata(into: vaultPngURL, payload: reembed96)
        let sha96 = try ImageIntegrityEngine.computeFileSHA256(url: vaultPngURL)
        try repo.updateAssetFileMetrics(
            assetId: pngAssetId,
            filename: pngCleanName,
            filePath: vaultPngURL.path,
            fileExtension: "png",
            currentSha256: sha96,
            pixelHash: fp96.pixelHash,
            dhash: fp96.dhash,
            width: fp96.width,
            height: fp96.height,
            fileSize: fp96.fileSize
        )

        let assetsAfter10 = try repo.fetchAssets()
        let metaAfter10 = ImageIntegrityEngine.extractMetadata(from: vaultPngURL)
        guard let asset10 = assetsAfter10.first(where: { $0.id == pngAssetId }),
              asset10.width == 96,
              asset10.height == 64,
              asset10.prompt == "demon girl in industrial office, red lighting",
              metaAfter10.embeddedMeta?.id == pngAssetId else {
            throw VerificationError.failed("Direct Vault edit metrics/prompt/metadata preservation failed")
        }
        print("[PASS] 10. File-Signature Thumbnail Invalidation & Direct Edit Metadata Preservation")

        // 11. Two-Way Affinity Sync (Atomic-Save Hardlink-Break Pull-Back & Re-Sync Safety)
        let placed11 = try repo.addPlacement(beatId: ch1Beats[0].id, assetId: pngAssetId)
        let assetsById11 = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets()).map { ($0.id, $0) })
        let placements11 = Dictionary(grouping: try repo.fetchPlacements(projectId: projects[0].id), by: \.beatId)
        let syncRes11 = try AffinitySyncEngine.syncChapter(
            exportRoot: affinityRoot,
            project: projects[0],
            chapter: ch1,
            chapterIndex: 0,
            beats: ch1Beats,
            placementsByBeat: placements11,
            assetsById: assetsById11
        )
        let ch1Files11 = try FileManager.default.contentsOfDirectory(
            at: syncRes11.folderURL,
            includingPropertiesForKeys: nil
        ).filter { $0.pathExtension.lowercased() == "png" }
        guard syncRes11.syncedCount == 1,
              let syncedFileURL11 = ch1Files11.first,
              FileManager.default.fileExists(atPath: AffinitySyncEngine.manifestFileURL(exportRoot: affinityRoot).path) else {
            throw VerificationError.failed("Check 11 initial Affinity chapter sync setup failed")
        }

        // Simulate Affinity Photo atomic save over synced file (breaks hardlink + newer mtime)
        let affinityEditTemp = tempRoot.appendingPathComponent("affinity_atomic_edit.png")
        try writePlainPNG(at: affinityEditTemp, width: 128, height: 64)
        _ = try FileManager.default.replaceItemAt(syncedFileURL11, withItemAt: affinityEditTemp)
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(2.0)],
            ofItemAtPath: syncedFileURL11.path
        )

        let detected11 = AffinitySyncEngine.detectDivergedEdits(
            exportRoot: affinityRoot,
            project: projects[0],
            assetsById: assetsById11
        )
        guard detected11.count == 1, detected11[0].assetId == pngAssetId else {
            throw VerificationError.failed("Diverged Affinity edit detection failed: count=\(detected11.count)")
        }

        // Pull back safely into Vault via temp copy + replaceItemAt
        let pullTemp11 = tempRoot.appendingPathComponent("pull_copy.png")
        try FileManager.default.copyItem(at: detected11[0].affinityFileURL, to: pullTemp11)
        _ = try FileManager.default.replaceItemAt(vaultPngURL, withItemAt: pullTemp11)
        let fp128 = ImageIntegrityEngine.computePixelFingerprint(url: vaultPngURL)
        _ = ImageIntegrityEngine.embedMetadata(
            into: vaultPngURL,
            payload: EmbeddedOmniVaultMetadata(
                id: pngAssetId,
                character: lilith.name,
                tags: afterNight,
                pixelHash: fp128.pixelHash
            )
        )
        let sha128 = try ImageIntegrityEngine.computeFileSHA256(url: vaultPngURL)
        try repo.updateAssetFileMetrics(
            assetId: pngAssetId,
            filename: pngCleanName,
            filePath: vaultPngURL.path,
            fileExtension: "png",
            currentSha256: sha128,
            pixelHash: fp128.pixelHash,
            dhash: fp128.dhash,
            width: fp128.width,
            height: fp128.height,
            fileSize: fp128.fileSize
        )
        AffinitySyncEngine.recordPulledEdit(detected11[0], exportRoot: affinityRoot, vaultFilePath: vaultPngURL.path)

        let refreshedAssetsById11 = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets()).map { ($0.id, $0) })
        let detectAfterPull = AffinitySyncEngine.detectDivergedEdits(
            exportRoot: affinityRoot,
            project: projects[0],
            assetsById: refreshedAssetsById11
        )
        guard detectAfterPull.isEmpty else {
            throw VerificationError.failed("Duplicate pull loop detected after recordPulledEdit")
        }

        // Re-sync chapter -> Affinity folder must keep 128x64 edit and never overwrite with older data
        let resync11 = try AffinitySyncEngine.syncChapter(
            exportRoot: affinityRoot,
            project: projects[0],
            chapter: ch1,
            chapterIndex: 0,
            beats: ch1Beats,
            placementsByBeat: placements11,
            assetsById: refreshedAssetsById11
        )
        let resyncedFiles11 = try FileManager.default.contentsOfDirectory(
            at: resync11.folderURL,
            includingPropertiesForKeys: nil
        ).filter { $0.pathExtension.lowercased() == "png" }
        guard let vaultFinal11 = refreshedAssetsById11[pngAssetId],
              vaultFinal11.width == 128,
              vaultFinal11.height == 64,
              vaultFinal11.prompt == "demon girl in industrial office, red lighting",
              let resyncedFile11 = resyncedFiles11.first else {
            throw VerificationError.failed("Vault state after Check 11 pull mismatch")
        }
        let resyncedFP11 = ImageIntegrityEngine.computePixelFingerprint(url: resyncedFile11)
        let detectAfterResync = AffinitySyncEngine.detectDivergedEdits(
            exportRoot: affinityRoot,
            project: projects[0],
            assetsById: refreshedAssetsById11
        )
        guard resyncedFP11.width == 128, resyncedFP11.height == 64, detectAfterResync.isEmpty else {
            throw VerificationError.failed("Post-pull re-sync dimensions or state mismatch: \(resyncedFP11.width)x\(resyncedFP11.height)")
        }
        try repo.removePlacement(id: placed11.id)
        print("[PASS] 11. Two-Way Affinity Sync (Detached Atomic-Save Pull-Back & Re-Sync Safety)")

        // 12. Smart Auto-Tagger (Positive Prompt + Filename, Single-Select Exclusivity & Character Match)
        let autoMatch = SmartAutoTagger.analyze(
            prompt: "lilith, standing, kneeling, walking, close-up, dark castle at night, ready for action",
            filename: "lilith_buero_01.png",
            existingTags: [],
            existingCharacterId: nil,
            availableTags: tags,
            characters: [lilith]
        )
        let lowerAuto = Set(autoMatch.matchedTags.map { $0.lowercased() })
        let poseMatches = ["standing", "kneeling"].filter { lowerAuto.contains($0) }
        guard autoMatch.matchedCharacterId == lilith.id,
              poseMatches.count == 1,
              lowerAuto.contains("walking"),
              lowerAuto.contains("close-up"),
              lowerAuto.contains("castle"),
              lowerAuto.contains("night"),
              lowerAuto.contains("büro"),
              !lowerAuto.contains("ready") else {
            throw VerificationError.failed("Smart Auto-Tagger failed: char=\(autoMatch.matchedCharacterName ?? "nil") tags=\(autoMatch.matchedTags)")
        }

        let autoExclusivityMatch = SmartAutoTagger.analyze(
            prompt: "standing, close-up",
            filename: "shot.png",
            existingTags: ["sitting", "forest"],
            existingCharacterId: lilith.id,
            availableTags: tags,
            characters: [lilith]
        )
        let lowerExcl = Set(autoExclusivityMatch.matchedTags.map { $0.lowercased() })
        guard !lowerExcl.contains("standing"),
              lowerExcl.contains("close-up"),
              autoExclusivityMatch.matchedCharacterId == nil else {
            throw VerificationError.failed("Auto-Tagger single-select guard failed: \(autoExclusivityMatch.matchedTags)")
        }
        print("[PASS] 12. Smart Auto-Tagger (Prompt + Filename, Single-Select Guard & Character Match)")

        // 13. Batch Rename Pattern Rendering & Two-Pass Swap Safety
        let renderedName = ImageIntegrityEngine.renderBatchFilename(
            pattern: "{character}_{tags}_{seq}_{shortId}",
            characterName: "Lilith",
            tags: ["Büro", "castle"],
            shortId: "a7f3",
            originalFilename: "raw.png",
            sequenceIndex: 3,
            sequencePadding: 2,
            ext: "png"
        )
        guard renderedName == "lilith_buero_castle_03_a7f3.png" else {
            throw VerificationError.failed("Batch rename render mismatch: \(renderedName)")
        }

        let swapDir = tempRoot.appendingPathComponent("SwapTest", isDirectory: true)
        try FileManager.default.createDirectory(at: swapDir, withIntermediateDirectories: true)
        let swapA = swapDir.appendingPathComponent("swap_a.png")
        let swapB = swapDir.appendingPathComponent("swap_b.png")
        try writePlainPNG(at: swapA, width: 32, height: 32)
        try writePlainPNG(at: swapB, width: 48, height: 32)
        let shaA = try ImageIntegrityEngine.computeFileSHA256(url: swapA)
        let shaB = try ImageIntegrityEngine.computeFileSHA256(url: swapB)

        let tmpA = swapDir.appendingPathComponent(".tmp_\(UUID().uuidString).png")
        let tmpB = swapDir.appendingPathComponent(".tmp_\(UUID().uuidString).png")
        try FileManager.default.moveItem(at: swapA, to: tmpA)
        try FileManager.default.moveItem(at: swapB, to: tmpB)
        try FileManager.default.moveItem(at: tmpA, to: swapB)
        try FileManager.default.moveItem(at: tmpB, to: swapA)
        let afterSwapASha = try ImageIntegrityEngine.computeFileSHA256(url: swapA)
        let afterSwapBSha = try ImageIntegrityEngine.computeFileSHA256(url: swapB)
        guard afterSwapASha == shaB && afterSwapBSha == shaA else {
            throw VerificationError.failed("Two-pass batch swap failed")
        }
        print("[PASS] 13. Batch Rename Pattern Rendering & Collision-Free Two-Pass Swap")

        // 14. Prompt Edit, Lossless PNG Prompt Embedding & Vault Health Out-of-Sync Detection
        try repo.updateAssetPrompt(
            assetId: pngAssetId,
            prompt: "edited cathedral interior, dramatic shadows",
            negativePrompt: "lowres, blurry",
            modelName: "IllustriousXL",
            seed: "998877"
        )
        let embedPromptOK = ImageIntegrityEngine.embedPromptMetadata(
            into: vaultPngURL,
            prompt: "edited cathedral interior, dramatic shadows",
            negativePrompt: "lowres, blurry",
            modelName: "IllustriousXL",
            seed: "998877"
        )
        let embedMeta14OK = ImageIntegrityEngine.embedMetadata(
            into: vaultPngURL,
            payload: EmbeddedOmniVaultMetadata(
                id: pngAssetId,
                character: lilith.name,
                tags: afterNight,
                pixelHash: fp128.pixelHash
            )
        )
        let extracted14 = ImageIntegrityEngine.extractMetadata(from: vaultPngURL)
        let dbAsset14 = (try repo.fetchAssets()).first(where: { $0.id == pngAssetId })
        guard embedPromptOK,
              embedMeta14OK,
              dbAsset14?.prompt == "edited cathedral interior, dramatic shadows",
              extracted14.prompt == "edited cathedral interior, dramatic shadows",
              extracted14.negativePrompt == "lowres, blurry",
              extracted14.modelName == "IllustriousXL",
              extracted14.seed == "998877",
              extracted14.embeddedMeta?.id == pngAssetId else {
            throw VerificationError.failed("Prompt edit/embed mismatch: prompt=\(extracted14.prompt ?? "nil") model=\(extracted14.modelName ?? "nil") seed=\(extracted14.seed ?? "nil")")
        }

        try writePlainPNG(at: vaultPngURL, width: 128, height: 64)
        guard ImageIntegrityEngine.extractMetadata(from: vaultPngURL).embeddedMeta == nil else {
            throw VerificationError.failed("Stripped PNG still reported embedded metadata")
        }
        _ = ImageIntegrityEngine.embedMetadata(
            into: vaultPngURL,
            payload: EmbeddedOmniVaultMetadata(
                id: pngAssetId,
                character: lilith.name,
                tags: afterNight,
                pixelHash: fp128.pixelHash
            )
        )
        guard ImageIntegrityEngine.extractMetadata(from: vaultPngURL).embeddedMeta?.id == pngAssetId else {
            throw VerificationError.failed("Re-embed after strip failed")
        }
        print("[PASS] 14. Prompt Edit, Lossless Prompt Embedding & Metadata Health Repair")

        // 15. Finish Status & Pre-Flight Report Tracking
        let png2AssetId = UUID().uuidString
        let png2ShortId = String(png2AssetId.prefix(4)).lowercased()
        let png2URL = tempRoot.appendingPathComponent("lilith_rework_\(png2ShortId).png")
        try writePlainPNG(at: png2URL, width: 140, height: 180)
        let png2Sha = try ImageIntegrityEngine.computeFileSHA256(url: png2URL)
        let png2FP = ImageIntegrityEngine.computePixelFingerprint(url: png2URL)
        try repo.insertAsset(
            VaultAsset(
                id: png2AssetId,
                shortId: png2ShortId,
                filename: png2URL.lastPathComponent,
                filePath: png2URL.path,
                originalFilename: png2URL.lastPathComponent,
                originalSha256: png2Sha,
                currentSha256: png2Sha,
                pixelHash: png2FP.pixelHash,
                dhash: png2FP.dhash,
                width: png2FP.width,
                height: png2FP.height,
                fileSize: png2FP.fileSize,
                fileExtension: "png",
                characterId: lilith.id,
                projectId: projects[0].id,
                tags: ["rework"]
            )
        )
        _ = try repo.ensureTag(name: "ready", category: "workflow")
        let tagsWithReady = try repo.toggleTagOnAsset(assetId: pngAssetId, tagName: "ready")
        guard tagsWithReady.contains("ready") else {
            throw VerificationError.failed("Could not set ready workflow tag on pngAssetId")
        }

        let targetBeat15 = ch1Beats.first ?? beats[0]
        _ = try repo.addPlacement(beatId: targetBeat15.id, assetId: pngAssetId)
        _ = try repo.addPlacement(beatId: targetBeat15.id, assetId: png2AssetId)

        let assetsMap15A = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets()).map { ($0.id, $0) })
        let preflightA = PublishExportEngine.buildPreFlightReport(
            chapters: try repo.fetchChapters(projectId: projects[0].id),
            beats: try repo.fetchBeats(projectId: projects[0].id),
            placements: try repo.fetchPlacements(projectId: projects[0].id),
            assetsById: assetsMap15A
        )
        guard preflightA.totalPlaced == 2,
              preflightA.finishedCount == 1,
              preflightA.reworkCount == 1,
              preflightA.unfinishedCount == 1,
              preflightA.isReadyToPublish == false else {
            throw VerificationError.failed("PreFlight partial check failed: placed=\(preflightA.totalPlaced) fin=\(preflightA.finishedCount) rew=\(preflightA.reworkCount)")
        }

        // Transition second image from rework -> ready (Finished ✓)
        let tags2Ready = try repo.toggleTagOnAsset(assetId: png2AssetId, tagName: "ready")
        guard tags2Ready.contains("ready") && !tags2Ready.contains("rework") else {
            throw VerificationError.failed("Workflow stage transition rework -> ready failed")
        }
        let assetsMap15B = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets()).map { ($0.id, $0) })
        let allChapters15 = try repo.fetchChapters(projectId: projects[0].id)
        let allBeats15 = try repo.fetchBeats(projectId: projects[0].id)
        let allPlacements15 = try repo.fetchPlacements(projectId: projects[0].id)
        let preflightB = PublishExportEngine.buildPreFlightReport(
            chapters: allChapters15,
            beats: allBeats15,
            placements: allPlacements15,
            assetsById: assetsMap15B
        )
        guard preflightB.finishedCount == 2,
              preflightB.unfinishedCount == 0,
              preflightB.isReadyToPublish == true else {
            throw VerificationError.failed("PreFlight ready check failed: fin=\(preflightB.finishedCount) unfin=\(preflightB.unfinishedCount)")
        }

        // Verify per-chapter Affinity & PDF links + Pre-Flight PDF telemetry
        let pdfBook = try repo.createProject(name: "PDF PreFlight Book", volume: "Vol. 01")
        let chIntro = try repo.createChapter(projectId: pdfBook.id, title: "Intro Chapter")
        let chFinale = try repo.createChapter(projectId: pdfBook.id, title: "Finale Chapter")
        let publishDir = tempRoot.appendingPathComponent("PublishTest", isDirectory: true)
        try FileManager.default.createDirectory(at: publishDir, withIntermediateDirectories: true)

        let affIntroURL = publishDir.appendingPathComponent("01_intro.afpub")
        try Data("AFPUB_PLACEHOLDER".utf8).write(to: affIntroURL)
        let chIntroPdfURL = publishDir.appendingPathComponent("01_intro.pdf")
        let chFinalePdfURL = publishDir.appendingPathComponent("02_finale.pdf")
        try writeTestPDF(at: chIntroPdfURL, pageCount: 2)
        try writeTestPDF(at: chFinalePdfURL, pageCount: 3)

        try repo.setChapterAffinityFile(chapterId: chIntro.id, filePath: affIntroURL.path)
        try repo.setChapterPdfFile(chapterId: chIntro.id, filePath: chIntroPdfURL.path)

        let pdfChaptersPartial = try repo.fetchChapters(projectId: pdfBook.id)
        guard pdfChaptersPartial.count == 2,
              pdfChaptersPartial[0].affinityFilePath == affIntroURL.path,
              pdfChaptersPartial[0].chapterPdfPath == chIntroPdfURL.path,
              pdfChaptersPartial[1].chapterPdfPath == nil else {
            throw VerificationError.failed("Chapter Affinity/PDF SQLite persistence mismatch")
        }

        let pdfPreA = PublishExportEngine.buildPreFlightReport(
            chapters: pdfChaptersPartial,
            beats: try repo.fetchBeats(projectId: pdfBook.id),
            placements: try repo.fetchPlacements(projectId: pdfBook.id),
            assetsById: assetsMap15B
        )
        guard pdfPreA.totalChapters == 2,
              pdfPreA.chaptersWithAffinityCount == 1,
              pdfPreA.chaptersWithReadyPdfCount == 1,
              pdfPreA.chaptersMissingPdf.count == 1,
              pdfPreA.totalPdfPages == 2,
              pdfPreA.isPdfMergeReady == false else {
            throw VerificationError.failed("Chapter PDF partial PreFlight mismatch: ready=\(pdfPreA.chaptersWithReadyPdfCount) missing=\(pdfPreA.chaptersMissingPdf.count) pages=\(pdfPreA.totalPdfPages)")
        }
        print("[PASS] 15. Finish Status, Chapter Links & Pre-Flight Report Tracking")

        // 16. Strict Chapter PDF Validation & Final PDF/X-1a Merge (Lossless PyPDF2 + Optional ICC Ghostscript)
        let outLosslessURL = publishDir.appendingPathComponent("book_lossless.pdf")
        var didBlockMissingChapter = false
        do {
            _ = try PublishExportEngine.mergeChapterPDFs(
                report: pdfPreA,
                destinationPDFURL: outLosslessURL,
                iccProfile: .none,
                documentTitle: pdfBook.name
            )
        } catch PublishExportError.missingChapterPDFs(let missingList) {
            didBlockMissingChapter = missingList.count == 1 && missingList[0].contains("Finale Chapter")
        }
        guard didBlockMissingChapter else {
            throw VerificationError.failed("Expected missingChapterPDFs error when Chapter 2 PDF is missing")
        }

        try repo.setChapterPdfFile(chapterId: chFinale.id, filePath: chFinalePdfURL.path)
        let pdfPreB = PublishExportEngine.buildPreFlightReport(
            chapters: try repo.fetchChapters(projectId: pdfBook.id),
            beats: try repo.fetchBeats(projectId: pdfBook.id),
            placements: try repo.fetchPlacements(projectId: pdfBook.id),
            assetsById: assetsMap15B
        )
        guard pdfPreB.isPdfMergeReady,
              pdfPreB.chaptersWithReadyPdfCount == 2,
              pdfPreB.totalPdfPages == 5 else {
            throw VerificationError.failed("Chapter PDF complete PreFlight mismatch")
        }

        let losslessRes = try PublishExportEngine.mergeChapterPDFs(
            report: pdfPreB,
            destinationPDFURL: outLosslessURL,
            iccProfile: .none,
            documentTitle: pdfBook.name
        )
        let losslessData = try Data(contentsOf: outLosslessURL)
        let losslessAscii = String(decoding: losslessData, as: UTF8.self)
        let losslessDoc = PDFDocument(url: outLosslessURL)
        guard losslessRes.mergedChapterCount == 2,
              losslessRes.totalPageCount == 5,
              losslessDoc?.pageCount == 5,
              String(data: losslessData.prefix(4), encoding: .ascii) == "%PDF",
              losslessAscii.contains("/GTS_PDFXVersion"),
              losslessAscii.contains("/Trapped /False") else {
            throw VerificationError.failed("Lossless PyPDF2 merge verification failed: pages=\(losslessDoc?.pageCount ?? -1)")
        }

        if PublishExportEngine.findGhostscript() != nil,
           let iccProfile = PublishICCProfileOption.discoverCMYKProfiles().first(where: { $0.filePath != nil }) {
            let outICCURL = publishDir.appendingPathComponent("book_pdfx1a_icc.pdf")
            let iccRes = try PublishExportEngine.mergeChapterPDFs(
                report: pdfPreB,
                destinationPDFURL: outICCURL,
                iccProfile: iccProfile,
                documentTitle: pdfBook.name
            )
            let iccData = try Data(contentsOf: outICCURL)
            let iccAscii = String(decoding: iccData, as: UTF8.self)
            let iccDoc = PDFDocument(url: outICCURL)
            guard iccRes.mergedChapterCount == 2,
                  iccRes.totalPageCount == 5,
                  iccDoc?.pageCount == 5,
                  String(data: iccData.prefix(4), encoding: .ascii) == "%PDF",
                  iccAscii.contains("/OutputIntents"),
                  iccAscii.contains("/GTS_PDFX") else {
                throw VerificationError.failed("Ghostscript ICC PDF/X-1a merge failed: pages=\(iccDoc?.pageCount ?? -1)")
            }
        }
        print("[PASS] 16. Strict Chapter PDF Validation & Final PDF/X-1a Merge")

        // 17. Per-Project Workspace Isolation (Assets, Characters, Duplicate Scope & Folders)
        let projIsoA = try repo.createProject(name: "Neon Heist", volume: "Vol. 01")
        let projIsoB = try repo.createProject(name: "Cyber Noir", volume: "Vol. 01")
        guard projIsoA.folderSlug == "neon-heist", projIsoB.folderSlug == "cyber-noir" else {
            throw VerificationError.failed("Unexpected folderSlug: A=\(projIsoA.folderSlug) B=\(projIsoB.folderSlug)")
        }

        let charKira = try repo.createCharacter(projectId: projIsoA.id, name: "Kira")
        _ = try repo.createCharacter(projectId: projIsoB.id, name: "Dante")
        let charsA = try repo.fetchCharacters(projectId: projIsoA.id)
        let charsB = try repo.fetchCharacters(projectId: projIsoB.id)
        guard charsA.map(\.name) == ["Kira"], charsB.map(\.name) == ["Dante"] else {
            throw VerificationError.failed("Per-project character isolation failed: A=\(charsA.map(\.name)) B=\(charsB.map(\.name))")
        }

        let isoPngURL = publishDir.appendingPathComponent("kira_iso_17.png")
        try writePlainPNG(at: isoPngURL, width: 160, height: 220)
        let isoSha = try ImageIntegrityEngine.computeFileSHA256(url: isoPngURL)
        let isoFP = ImageIntegrityEngine.computePixelFingerprint(url: isoPngURL)
        let isoAsset = VaultAsset(
            id: UUID().uuidString,
            shortId: "k17a",
            filename: isoPngURL.lastPathComponent,
            filePath: isoPngURL.path,
            originalFilename: isoPngURL.lastPathComponent,
            originalSha256: isoSha,
            currentSha256: isoSha,
            pixelHash: isoFP.pixelHash,
            dhash: isoFP.dhash,
            width: isoFP.width,
            height: isoFP.height,
            fileSize: isoFP.fileSize,
            fileExtension: "png",
            characterId: charKira.id,
            projectId: projIsoA.id
        )
        try repo.insertAsset(isoAsset)

        let assetsA = try repo.fetchAssets(projectId: projIsoA.id)
        let assetsB = try repo.fetchAssets(projectId: projIsoB.id)
        let dupInA = try repo.findExistingAsset(embeddedId: nil, sha256: isoSha, pixelHash: isoFP.pixelHash, projectId: projIsoA.id)
        let dupInB = try repo.findExistingAsset(embeddedId: nil, sha256: isoSha, pixelHash: isoFP.pixelHash, projectId: projIsoB.id)
        let countsMap = try repo.fetchProjectAssetCounts()

        guard assetsA.count == 1,
              assetsB.isEmpty,
              dupInA?.id == isoAsset.id,
              dupInB == nil,
              countsMap[projIsoA.id] == 1,
              (countsMap[projIsoB.id] ?? 0) == 0 else {
            throw VerificationError.failed("Per-project asset/duplicate isolation failed")
        }
        print("[PASS] 17. Per-Project Workspace Isolation (Assets, Characters, Duplicate Scope & Folders)")

        // 18. Story Overview Screen-Time Analytics & Co-Star Persistence
        let projSaga = try repo.createProject(name: "Screen Time Saga", volume: "Vol. 01")
        let charAlice = try repo.createCharacter(projectId: projSaga.id, name: "Alice")
        let charBob = try repo.createCharacter(projectId: projSaga.id, name: "Bob")
        let charZoe = try repo.createCharacter(projectId: projSaga.id, name: "UnusedZoe")

        let sagaCh1 = try repo.createChapter(projectId: projSaga.id, title: "Ch 1: Opening")
        let sagaCh2 = try repo.createChapter(projectId: projSaga.id, title: "Ch 2: Climax")
        let sagaBeats = try repo.fetchBeats(projectId: projSaga.id)
        guard let sagaBeat1 = sagaBeats.first(where: { $0.chapterId == sagaCh1.id }),
              let sagaBeat2 = sagaBeats.first(where: { $0.chapterId == sagaCh2.id }) else {
            throw VerificationError.failed("Expected auto-created beats for Screen Time Saga chapters")
        }

        func makeSagaAsset(name: String, primaryId: String?, coStarIds: [String]) throws -> VaultAsset {
            let fileURL = publishDir.appendingPathComponent(name)
            try writePlainPNG(at: fileURL, width: 120, height: 180)
            let sha = try ImageIntegrityEngine.computeFileSHA256(url: fileURL)
            let fp = ImageIntegrityEngine.computePixelFingerprint(url: fileURL)
            let asset = VaultAsset(
                id: UUID().uuidString,
                shortId: String(UUID().uuidString.prefix(6)).lowercased(),
                filename: name,
                filePath: fileURL.path,
                originalFilename: name,
                originalSha256: sha,
                currentSha256: sha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                width: fp.width,
                height: fp.height,
                fileSize: fp.fileSize,
                fileExtension: "png",
                characterId: primaryId,
                secondaryCharacterIds: coStarIds,
                projectId: projSaga.id
            )
            try repo.insertAsset(asset)
            return asset
        }

        let sagaAsset1 = try makeSagaAsset(name: "saga_p1.png", primaryId: charAlice.id, coStarIds: [charBob.id])
        let sagaAsset2 = try makeSagaAsset(name: "saga_p2.png", primaryId: charAlice.id, coStarIds: [])
        let sagaAsset3 = try makeSagaAsset(name: "saga_p3.png", primaryId: charBob.id, coStarIds: [charAlice.id])
        let sagaAsset4 = try makeSagaAsset(name: "saga_p4.png", primaryId: nil, coStarIds: [])
        let sagaPromoTemp = try makeSagaAsset(name: "saga_promo_temp.png", primaryId: charAlice.id, coStarIds: [charBob.id])

        // Verify promoting Co-Star Bob -> Primary removes Bob from secondaryCharacterIds
        try repo.setAssetCharacter(assetId: sagaPromoTemp.id, characterId: charBob.id)
        let reloadedSagaAssets = try repo.fetchAssets(projectId: projSaga.id)
        guard let promoReloaded = reloadedSagaAssets.first(where: { $0.id == sagaPromoTemp.id }),
              promoReloaded.characterId == charBob.id,
              promoReloaded.secondaryCharacterIds.isEmpty else {
            throw VerificationError.failed("Promoting Co-Star to Primary did not deduplicate secondaryCharacterIds")
        }

        // Verify Co-Star round-trip on Asset 1
        guard let asset1Reloaded = reloadedSagaAssets.first(where: { $0.id == sagaAsset1.id }),
              asset1Reloaded.secondaryCharacterIds == [charBob.id] else {
            throw VerificationError.failed("SQLite round-trip of secondaryCharacterIds failed")
        }

        _ = try repo.addPlacement(beatId: sagaBeat1.id, assetId: sagaAsset1.id)
        _ = try repo.addPlacement(beatId: sagaBeat1.id, assetId: sagaAsset2.id)
        _ = try repo.addPlacement(beatId: sagaBeat2.id, assetId: sagaAsset3.id)
        _ = try repo.addPlacement(beatId: sagaBeat2.id, assetId: sagaAsset4.id)

        let sagaChapters = try repo.fetchChapters(projectId: projSaga.id)
        let sagaChars = try repo.fetchCharacters(projectId: projSaga.id)
        let sagaPlacements = try repo.fetchPlacements(projectId: projSaga.id)
        let sagaAssetsMap = Dictionary(uniqueKeysWithValues: reloadedSagaAssets.map { ($0.id, $0) })
        let sagaOrderedPages = PublishExportEngine.buildOrderedStoryPages(
            chapters: sagaChapters,
            beats: sagaBeats,
            placements: sagaPlacements,
            assetsById: sagaAssetsMap
        )

        let overviewReport = StoryOverviewEngine.buildReport(
            chapters: sagaChapters,
            characters: sagaChars,
            orderedPages: sagaOrderedPages
        )
        let aliceRow = overviewReport.characterRows.first(where: { $0.character.id == charAlice.id })
        let bobRow = overviewReport.characterRows.first(where: { $0.character.id == charBob.id })
        let zoeRow = overviewReport.characterRows.first(where: { $0.character.id == charZoe.id })

        guard overviewReport.totalStoryPages == 4,
              overviewReport.unassignedTotalPages == 1,
              abs(overviewReport.unassignedPercent - 25.0) < 0.01,
              overviewReport.activeCastCount == 2,
              overviewReport.totalCastCount == 3,
              overviewReport.unusedCastCount == 1,
              let aliceRow, aliceRow.totalPages == 3, aliceRow.leadPages == 2, aliceRow.coStarPages == 1,
              abs(aliceRow.screenTimePercent - 75.0) < 0.01,
              aliceRow.chaptersPresentCount == 2,
              aliceRow.firstAppearanceChapterNumber == 1, aliceRow.firstAppearancePageNumber == 1,
              aliceRow.lastAppearanceChapterNumber == 2, aliceRow.lastAppearancePageNumber == 3,
              aliceRow.cellsByChapterId[sagaCh1.id]?.leadCount == 2,
              aliceRow.cellsByChapterId[sagaCh2.id]?.coStarCount == 1,
              let bobRow, bobRow.totalPages == 2, bobRow.leadPages == 1, bobRow.coStarPages == 1,
              abs(bobRow.screenTimePercent - 50.0) < 0.01,
              bobRow.firstAppearanceChapterNumber == 1, bobRow.firstAppearancePageNumber == 1,
              bobRow.lastAppearanceChapterNumber == 2, bobRow.lastAppearancePageNumber == 3,
              let zoeRow, zoeRow.isUnused == true else {
            throw VerificationError.failed("StoryOverviewEngine calculations mismatch")
        }

        let sortedDesc = overviewReport.sortedRows(by: .screenTime, includeUnused: false)
        let validIds18 = Set(sagaChars.map(\.id))
        let aliceCh2Matches = overviewReport.matchingPages(
            for: .character(characterId: charAlice.id, chapterId: sagaCh2.id),
            orderedPages: sagaOrderedPages,
            validCharacterIds: validIds18
        )
        let unassignedMatches = overviewReport.matchingPages(
            for: .unassigned(chapterId: nil),
            orderedPages: sagaOrderedPages,
            validCharacterIds: validIds18
        )
        guard sortedDesc.map(\.character.id) == [charAlice.id, charBob.id],
              aliceCh2Matches.count == 1 && aliceCh2Matches[0].isLead == false && aliceCh2Matches[0].page.globalPageNumber == 3,
              unassignedMatches.count == 1 && unassignedMatches[0].page.asset.id == sagaAsset4.id else {
            throw VerificationError.failed("StoryOverviewReport sorting or matchingPages failed")
        }

        // Verify deleting Bob cleans up both character_id and asset_secondary_characters
        try repo.deleteCharacter(id: charBob.id)
        let afterDeleteAssets = try repo.fetchAssets(projectId: projSaga.id)
        let a1After = afterDeleteAssets.first(where: { $0.id == sagaAsset1.id })
        let a3After = afterDeleteAssets.first(where: { $0.id == sagaAsset3.id })
        guard a1After?.secondaryCharacterIds.isEmpty == true,
              a3After?.characterId == nil else {
            throw VerificationError.failed("Deleting character did not clean up primary/co-star references")
        }

        print("[PASS] 18. Story Overview Screen-Time Analytics & Co-Star Persistence")

        // 19. Rolling SQLite Backups, Live Restore, Placement Notes & Open Gaps Report
        let backupDir19 = tempRoot.appendingPathComponent("BackupsTest", isDirectory: true)
        let safetyDir19 = tempRoot.appendingPathComponent("SafetyPreRestore", isDirectory: true)
        let t0 = Date(timeIntervalSince1970: 1_760_000_000)

        let m1 = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .tenMinute, now: t0)
        let m2 = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .tenMinute, now: t0.addingTimeInterval(1))
        let m3 = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .tenMinute, now: t0.addingTimeInterval(2))
        _ = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .hourly, now: t0.addingTimeInterval(3))
        let h2 = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .hourly, now: t0.addingTimeInterval(4))

        let inv19 = DatabaseBackupEngine.listBackups(in: backupDir19)
        let tenNames = inv19.tenMinute.map(\.lastPathComponent)
        guard inv19.tenMinute.count == 2,
              !tenNames.contains(m1.url.lastPathComponent),
              tenNames.contains(m2.url.lastPathComponent),
              tenNames.contains(m3.url.lastPathComponent),
              inv19.hourly.count == 1,
              inv19.hourly.first?.lastPathComponent == h2.url.lastPathComponent else {
            throw VerificationError.failed("Rolling backup retention counts mismatch: 10min=\(tenNames) hr=\(inv19.hourly.map(\.lastPathComponent))")
        }

        // Snapshot -> mutate DB -> live restore -> verify rollback + pre_restore safety copy
        let snap19 = try DatabaseBackupEngine.performBackup(repository: repo, folderURL: backupDir19, tier: .manual, now: t0.addingTimeInterval(5))
        let transientProj = try repo.createProject(name: "Transient Post-Backup Project", volume: "Vol. 99")
        guard (try repo.fetchProjects()).contains(where: { $0.id == transientProj.id }) else {
            throw VerificationError.failed("Failed to insert transient project before restore test")
        }

        let safetyURL19 = try repo.restoreDatabase(fromPath: snap19.url.path, safetyBackupDirectory: safetyDir19)
        let projectsAfterRestore = try repo.fetchProjects()
        guard FileManager.default.fileExists(atPath: safetyURL19.path),
              safetyURL19.lastPathComponent.hasPrefix("omnivaultx_pre_restore_"),
              !projectsAfterRestore.contains(where: { $0.id == transientProj.id }),
              projectsAfterRestore.contains(where: { $0.id == projSaga.id }) else {
            throw VerificationError.failed("Live SQLite restore or pre_restore safety copy failed")
        }

        // Placement notes persistence + Chapter Script export
        let sagaPlacements19 = try repo.fetchPlacements(projectId: projSaga.id)
        guard let firstPlacement19 = sagaPlacements19.first else {
            throw VerificationError.failed("Expected Saga placement for notes verification")
        }
        let bubbleText19 = "Kira: Hold the line!\nSFX: KRAKOOM!"
        try repo.updatePlacementNotes(placementId: firstPlacement19.id, notes: bubbleText19)
        let updatedPlacements19 = try repo.fetchPlacements(projectId: projSaga.id)
        let updatedFirst19 = updatedPlacements19.first(where: { $0.id == firstPlacement19.id })
        let updatedAssets19 = Dictionary(uniqueKeysWithValues: (try repo.fetchAssets(projectId: projSaga.id)).map { ($0.id, $0) })
        let updatedPages19 = PublishExportEngine.buildOrderedStoryPages(
            chapters: try repo.fetchChapters(projectId: projSaga.id),
            beats: try repo.fetchBeats(projectId: projSaga.id),
            placements: updatedPlacements19,
            assetsById: updatedAssets19
        )
        let ch1Script = StoryChapterScriptExporter.renderChapterScript(
            chapter: sagaCh1,
            chapterNumber: 1,
            pages: updatedPages19.filter { $0.chapter.id == sagaCh1.id }
        )
        guard updatedFirst19?.notes == bubbleText19,
              ch1Script.contains("Kira: Hold the line!"),
              ch1Script.contains("SFX: KRAKOOM!") else {
            throw VerificationError.failed("Placement notes or Chapter Script exporter failed")
        }

        // Open Gaps Checklist calculation (Filled 3/3, Partial 1/4, Empty 0/2)
        let gapsProj = try repo.createProject(name: "Gaps Audit Book", volume: "Vol. 01")
        let gapsCh = try repo.createChapter(projectId: gapsProj.id, title: "Gap Chapter")
        guard var gapBeatFilled = (try repo.fetchBeats(projectId: gapsProj.id)).first else {
            throw VerificationError.failed("Expected default starter beat for gaps chapter")
        }
        gapBeatFilled.targetPages = 3
        try repo.updateBeat(gapBeatFilled)
        let gapBeatPartial = try repo.createBeat(chapterId: gapsCh.id, title: "Partial Beat", description: "Need 3 more", targetPages: 4)
        let gapBeatEmpty = try repo.createBeat(chapterId: gapsCh.id, title: "Empty Beat", description: "Missing establishing shot", targetPages: 2)

        _ = try repo.addPlacement(beatId: gapBeatFilled.id, assetId: sagaAsset1.id)
        _ = try repo.addPlacement(beatId: gapBeatFilled.id, assetId: sagaAsset2.id)
        _ = try repo.addPlacement(beatId: gapBeatFilled.id, assetId: sagaAsset3.id)
        _ = try repo.addPlacement(beatId: gapBeatPartial.id, assetId: sagaAsset4.id)

        let gapsReport = StoryOverviewEngine.buildOpenGapsReport(
            chapters: try repo.fetchChapters(projectId: gapsProj.id),
            beats: try repo.fetchBeats(projectId: gapsProj.id),
            placements: try repo.fetchPlacements(projectId: gapsProj.id)
        )
        let emptyOnlyGroups = gapsReport.filteredGroups(by: .emptyOnly)
        let shotList = gapsReport.renderShotListText(projectName: gapsProj.name, filter: .allGaps)
        guard gapsReport.totalMissingPages == 5,
              gapsReport.emptyBeatCount == 1,
              gapsReport.partialBeatCount == 1,
              gapsReport.completedBeatCount == 1,
              gapsReport.totalBeatCount == 3,
              emptyOnlyGroups.count == 1,
              emptyOnlyGroups[0].beatGaps.map(\.beat.id) == [gapBeatEmpty.id],
              shotList.contains("[ ] Empty Beat — 0/2p (2 missing)"),
              shotList.contains("[ ] Partial Beat — 1/4p (3 missing)"),
              !shotList.contains(gapBeatFilled.title) else {
            throw VerificationError.failed("Open Gaps Report calculations or shot list formatting failed")
        }

        print("[PASS] 19. Rolling SQLite Backups, Live Restore, Placement Notes & Open Gaps Report")

        // 20. Story Doctor Audits, Motifs, Pairings, Pacing & Full Audit Report
        let docProj = try repo.createProject(name: "Doctor Audit Book", volume: "Vol. 01")
        let nova = try repo.createCharacter(projectId: docProj.id, name: "Nova")
        let rex = try repo.createCharacter(projectId: docProj.id, name: "Rex")

        let dCh1 = try repo.createChapter(projectId: docProj.id, title: "Ch 1: Setup", targetPages: 4)
        let dCh2 = try repo.createChapter(projectId: docProj.id, title: "Ch 2: Interlude", targetPages: 4)
        let dCh3 = try repo.createChapter(projectId: docProj.id, title: "Ch 3: Fallout", targetPages: 4)
        let dCh4 = try repo.createChapter(projectId: docProj.id, title: "Ch 4: Return", targetPages: 4)

        let docBeats = try repo.fetchBeats(projectId: docProj.id)
        guard let b1 = docBeats.first(where: { $0.chapterId == dCh1.id }),
              let b2 = docBeats.first(where: { $0.chapterId == dCh2.id }),
              let b3 = docBeats.first(where: { $0.chapterId == dCh3.id }),
              let b4 = docBeats.first(where: { $0.chapterId == dCh4.id }) else {
            throw VerificationError.failed("Expected starter beats for Doctor Audit Book")
        }

        func makeDocAsset(
            name: String,
            primaryId: String?,
            coStarIds: [String],
            tags: [String],
            width: Int = 120,
            height: Int = 180
        ) throws -> VaultAsset {
            let url = publishDir.appendingPathComponent(name)
            try writePlainPNG(at: url, width: width, height: height)
            let sha = try ImageIntegrityEngine.computeFileSHA256(url: url)
            let fp = ImageIntegrityEngine.computePixelFingerprint(url: url)
            let asset = VaultAsset(
                id: UUID().uuidString,
                shortId: String(UUID().uuidString.prefix(6)).lowercased(),
                filename: name,
                filePath: url.path,
                originalFilename: name,
                originalSha256: sha,
                currentSha256: sha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                width: fp.width,
                height: fp.height,
                fileSize: fp.fileSize,
                fileExtension: "png",
                characterId: primaryId,
                secondaryCharacterIds: coStarIds,
                projectId: docProj.id,
                tags: tags
            )
            try repo.insertAsset(asset)
            return asset
        }

        // Ch 1: Duo (Nova + Rex), plus 3 straight "medium shot" pages, one with 55-word dialogue wall
        let da1 = try makeDocAsset(name: "doc_1.png", primaryId: nova.id, coStarIds: [rex.id], tags: ["medium shot", "standing"])
        let da2 = try makeDocAsset(name: "doc_2.png", primaryId: rex.id, coStarIds: [], tags: ["medium shot"])
        let da3 = try makeDocAsset(name: "doc_3.png", primaryId: rex.id, coStarIds: [], tags: ["medium shot", "paperwork"])
        // Ch 2 & Ch 3: Rex only (so Nova has 2-chapter dormancy gap across Ch 2-3), reusing da2 to trigger duplicate
        let da4 = try makeDocAsset(name: "doc_4.png", primaryId: rex.id, coStarIds: [], tags: ["close-up"])
        // Ch 4: Nova returns!
        let da5 = try makeDocAsset(name: "doc_5.png", primaryId: nova.id, coStarIds: [], tags: ["wide shot"])

        let dp1 = try repo.addPlacement(beatId: b1.id, assetId: da1.id)
        _ = try repo.addPlacement(beatId: b1.id, assetId: da2.id)
        _ = try repo.addPlacement(beatId: b1.id, assetId: da3.id)
        _ = try repo.addPlacement(beatId: b2.id, assetId: da2.id) // duplicate placement of da2
        _ = try repo.addPlacement(beatId: b3.id, assetId: da4.id)
        let dp6 = try repo.addPlacement(beatId: b4.id, assetId: da5.id)

        // Add 55-word speech bubble wall on dp1 & motif mention on dp6 notes
        let longText = (1...55).map { "word\($0)" }.joined(separator: " ")
        try repo.updatePlacementNotes(placementId: dp1.id, notes: longText)
        try repo.updatePlacementNotes(placementId: dp6.id, notes: "Form 404B paperwork signed!")

        // Motif SQLite persistence: requires >= 2 matches/chapter matching "paperwork"
        let motifRule = StoryMotifRule(
            projectId: docProj.id,
            label: "Admin Paperwork",
            matchTags: ["paperwork"],
            matchInNotesAndPrompts: true,
            minPerChapter: 2,
            maxPerChapter: nil,
            maxGapChapters: 2
        )
        try repo.upsertStoryMotif(motifRule)
        let fetchedMotifs = try repo.fetchStoryMotifs(projectId: docProj.id)
        guard fetchedMotifs.count == 1 && fetchedMotifs[0].label == "Admin Paperwork" else {
            throw VerificationError.failed("Motif SQLite persistence failed")
        }

        let dChapters = try repo.fetchChapters(projectId: docProj.id)
        let dBeats = try repo.fetchBeats(projectId: docProj.id)
        let dPlacements = try repo.fetchPlacements(projectId: docProj.id)
        let dChars = try repo.fetchCharacters(projectId: docProj.id)
        let dAssets = try repo.fetchAssets(projectId: docProj.id)
        let dAssetsMap = Dictionary(uniqueKeysWithValues: dAssets.map { ($0.id, $0) })
        let dOrderedPages = PublishExportEngine.buildOrderedStoryPages(
            chapters: dChapters,
            beats: dBeats,
            placements: dPlacements,
            assetsById: dAssetsMap
        )
        let dPreFlight = PublishExportEngine.buildPreFlightReport(
            chapters: dChapters,
            beats: dBeats,
            placements: dPlacements,
            assetsById: dAssetsMap
        )

        let customThresholds = StoryAuditThresholds(
            maxConsecutiveSameTag: 3,
            dhashSimilarityThreshold: -1, // disable accidental dhash match between plain gradients
            maxWordsPerPage: 50,
            maxConsecutiveDialoguePages: 6,
            maxDormancyChapters: 2,
            maxChapterDominancePercent: 85.0,
            minResolutionPx: 1200,
            chapterOverlengthPercent: 125.0
        )

        let docAnalytics = StoryAnalyticsEngine.buildAnalytics(
            projectName: docProj.name,
            chapters: dChapters,
            beats: dBeats,
            placements: dPlacements,
            characters: dChars,
            orderedPages: dOrderedPages,
            preFlightReport: dPreFlight,
            motifs: fetchedMotifs,
            dismissedFindingKeys: try repo.fetchDismissedAuditKeys(projectId: docProj.id),
            thresholds: customThresholds
        )

        let findingIds = Set(docAnalytics.activeFindings.map(\.id))
        let hasCameraRun = findingIds.contains { $0.hasPrefix("monotony.tag.camera.medium shot.") }
        let hasDialogueWall = findingIds.contains("dialogue.wall.\(dp1.id)")
        let hasDormancy = findingIds.contains { $0.hasPrefix("character.dormancy.\(nova.id).") }
        let hasDuplicate = findingIds.contains("structure.duplicate.\(da2.id)")
        let hasLowRes = findingIds.contains("structure.lowres.\(dp1.id)")
        let hasMotifBelowMin = findingIds.contains("motif.below_min.\(motifRule.id).\(dCh1.id)")
        let hasMotifGap = findingIds.contains("motif.gap.\(motifRule.id)")
        let ch4MotifMatch = StoryAnalyticsEngine.matchingPages(forMotif: motifRule, chapterId: dCh4.id, orderedPages: dOrderedPages)

        guard hasCameraRun,
              hasDialogueWall,
              hasDormancy,
              hasDuplicate,
              hasLowRes,
              hasMotifBelowMin,
              hasMotifGap,
              ch4MotifMatch.count == 1 && ch4MotifMatch[0].page.placement.id == dp6.id,
              docAnalytics.pairings.count == 1 && docAnalytics.pairings[0].sharedPagesCount == 1 else {
            throw VerificationError.failed("Story Doctor checks/motifs/pairings mismatch: keys=\(findingIds)")
        }

        // Dismiss one finding & verify SQLite round-trip
        try repo.setAuditFindingDismissed(projectId: docProj.id, findingKey: "dialogue.wall.\(dp1.id)", dismissed: true)
        let dismissedSet20 = try repo.fetchDismissedAuditKeys(projectId: docProj.id)
        let afterDismissAnalytics = StoryAnalyticsEngine.buildAnalytics(
            projectName: docProj.name,
            chapters: dChapters,
            beats: dBeats,
            placements: dPlacements,
            characters: dChars,
            orderedPages: dOrderedPages,
            preFlightReport: dPreFlight,
            motifs: fetchedMotifs,
            dismissedFindingKeys: dismissedSet20,
            thresholds: customThresholds
        )
        guard afterDismissAnalytics.dismissedFindings.contains(where: { $0.id == "dialogue.wall.\(dp1.id)" }),
              !afterDismissAnalytics.activeFindings.contains(where: { $0.id == "dialogue.wall.\(dp1.id)" }) else {
            throw VerificationError.failed("Dismissal persistence failed in Story Doctor")
        }

        // Verify 11-category Tag Mix & full Markdown Report
        let camMix = StoryAnalyticsEngine.buildTagMix(categoryId: "camera", chapters: dChapters, orderedPages: dOrderedPages)
        let docOverviewRep = StoryOverviewEngine.buildReport(chapters: dChapters, characters: dChars, orderedPages: dOrderedPages)
        let docGapsRep = StoryOverviewEngine.buildOpenGapsReport(chapters: dChapters, beats: dBeats, placements: dPlacements)
        let fullMd = StoryAnalyticsEngine.renderFullAuditMarkdownReport(
            projectName: docProj.name,
            analytics: afterDismissAnalytics,
            overviewReport: docOverviewRep,
            openGapsReport: docGapsRep
        )
        guard camMix.count == 4,
              camMix[0].slices.first?.tag == "medium shot" && camMix[0].slices.first?.count == 3,
              fullMd.contains("Book Health & Readiness"),
              fullMd.contains("Story Doctor Findings"),
              fullMd.contains("Top Character Pairings") else {
            throw VerificationError.failed("Tag Mix or Full Audit Markdown report failed")
        }

        try repo.deleteStoryMotif(id: motifRule.id)
        guard (try repo.fetchStoryMotifs(projectId: docProj.id)).isEmpty else {
            throw VerificationError.failed("Deleting motif failed")
        }

        print("[PASS] 20. Story Doctor Audits, Motifs, Pairings, Pacing & Full Audit Report")

        // 21. Vault Overview Analytics, Duplicates, Tag Merge/Cleanup, Model Hit Rates & Report
        let voProj = try repo.createProject(name: "Vault Overview Audit Test", volume: "Vol. 1")
        let kira = try repo.createCharacter(projectId: voProj.id, name: "Kira", species: "Fox", role: "Lead")
        let vex = try repo.createCharacter(projectId: voProj.id, name: "Vex", species: "Wolf", role: "Rival")
        _ = try repo.ensureTag(name: "orphan_custom_tag_99", category: "custom")
        _ = try repo.ensureTag(name: "close up", category: "custom")

        let voChapter = try repo.createChapter(projectId: voProj.id, title: "Intro")
        let voBeat = try repo.createBeat(chapterId: voChapter.id, title: "Opening", targetPages: 4)
        let voFileURL = publishDir.appendingPathComponent("vo_sample.png")
        try writePlainPNG(at: voFileURL, width: 64, height: 96)

        func insertVOAsset(
            name: String,
            ext: String = "png",
            width: Int = 1400,
            height: Int = 2100,
            fileSize: Int64 = 120_000,
            pixelHash: String,
            dhash: UInt64 = 0,
            primaryId: String?,
            tags: [String],
            prompt: String? = "comic illustration",
            modelName: String? = "SDXL-Draft",
            sourceTool: String = "ComfyUI",
            placeInStory: Bool = false
        ) throws -> VaultAsset {
            let id = UUID().uuidString
            let asset = VaultAsset(
                id: id,
                shortId: String(id.prefix(6)).lowercased(),
                filename: name,
                filePath: voFileURL.path,
                originalFilename: name,
                originalSha256: "sha_\(id)",
                currentSha256: "sha_\(id)",
                pixelHash: pixelHash,
                dhash: dhash,
                width: width,
                height: height,
                fileSize: fileSize,
                fileExtension: ext,
                characterId: primaryId,
                projectId: voProj.id,
                prompt: prompt,
                modelName: modelName,
                sourceTool: sourceTool,
                tags: tags
            )
            try repo.insertAsset(asset)
            if placeInStory {
                _ = try repo.addPlacement(beatId: voBeat.id, assetId: asset.id)
            }
            return asset
        }

        // Kira: 6 unused print-ready tagged renders (healthy reserve >= 5)
        for i in 1...6 {
            _ = try insertVOAsset(
                name: "kira_gem_\(i).png",
                pixelHash: "px.kira.\(i)",
                dhash: 0,
                primaryId: kira.id,
                tags: ["standing", "medium shot", "castle"]
            )
        }

        // Vex: 1 unused + 1 In Story (Flux-Comic-v2 100% hit rate; low reserve 1 < 5)
        _ = try insertVOAsset(
            name: "vex_unused.jpg",
            ext: "jpg",
            fileSize: 85_000,
            pixelHash: "px.vex.unused",
            dhash: 0,
            primaryId: vex.id,
            tags: ["sitting", "close-up", "castle"],
            sourceTool: "WebUI"
        )
        let vexStoryAsset = try insertVOAsset(
            name: "vex_story.png",
            pixelHash: "px.vex.story",
            dhash: 0,
            primaryId: vex.id,
            tags: ["action pose", "wide shot", "castle"],
            modelName: "Flux-Comic-v2",
            placeInStory: true
        )

        // Low-res + under-tagged asset
        _ = try insertVOAsset(
            name: "lowres_under.png",
            width: 800,
            height: 1200,
            pixelHash: "px.lowres",
            primaryId: kira.id,
            tags: ["standing"]
        )

        // Aspect outlier + near-duplicate custom tag "close up"
        let customTagAsset = try insertVOAsset(
            name: "landscape_closeup.png",
            width: 1800,
            height: 1200,
            pixelHash: "px.landscape",
            primaryId: vex.id,
            tags: ["close up", "standing", "castle"]
        )

        // Unassigned, untagged, no prompt
        _ = try insertVOAsset(
            name: "unassigned_blank.png",
            pixelHash: "px.blank",
            primaryId: nil,
            tags: [],
            prompt: nil,
            modelName: nil
        )

        // Exact pixel duplicate pair (Copy A placed in Story -> locked; Copy B unused -> trashable)
        let exactStoryCopy = try insertVOAsset(
            name: "exact_story.png",
            width: 1200,
            height: 1800,
            fileSize: 150_000,
            pixelHash: "px.exact_shared",
            primaryId: kira.id,
            tags: ["standing", "medium shot", "castle"],
            modelName: "Flux-Comic-v2",
            placeInStory: true
        )
        let exactUnusedCopy = try insertVOAsset(
            name: "exact_unused.png",
            width: 1400,
            height: 2100,
            fileSize: 210_000,
            pixelHash: "px.exact_shared",
            primaryId: kira.id,
            tags: ["standing", "medium shot", "castle"]
        )

        // Perceptual dHash near-duplicate pair (distance = 3 <= 8)
        let dhash1 = try insertVOAsset(
            name: "burst_a.png",
            fileSize: 190_000,
            pixelHash: "px.burst.a",
            dhash: 0x1111_2222_3333_4440,
            primaryId: kira.id,
            tags: ["standing", "medium shot", "castle"]
        )
        let dhash2 = try insertVOAsset(
            name: "burst_b.png",
            fileSize: 140_000,
            pixelHash: "px.burst.b",
            dhash: 0x1111_2222_3333_4447,
            primaryId: kira.id,
            tags: ["standing", "medium shot"]
        )

        let voAssets = try repo.fetchAssets(projectId: voProj.id)
        let voChars = try repo.fetchCharacters(projectId: voProj.id)
        let voTags = try repo.fetchTags()

        let voAnalytics = VaultOverviewEngine.buildAnalytics(
            assets: voAssets,
            characters: voChars,
            tags: voTags,
            healthReport: nil,
            dismissedDuplicateKeys: try repo.fetchDismissedDuplicateClusterKeys(projectId: voProj.id),
            duplicateSensitivity: .balanced,
            thresholds: .default
        )

        let exactCluster = voAnalytics.activeDuplicateClusters.first { c in
            c.assets.contains(where: { $0.id == exactStoryCopy.id }) && c.assets.contains(where: { $0.id == exactUnusedCopy.id })
        }
        let dhashCluster = voAnalytics.activeDuplicateClusters.first { c in
            c.assets.contains(where: { $0.id == dhash1.id }) && c.assets.contains(where: { $0.id == dhash2.id })
        }
        let kiraReserve = voAnalytics.characterReserveRows.first(where: { $0.character.id == kira.id })
        let vexReserve = voAnalytics.characterReserveRows.first(where: { $0.character.id == vex.id })
        let fluxModel = voAnalytics.modelStats.first(where: { $0.modelName == "Flux-Comic-v2" })
        let sdxlModel = voAnalytics.modelStats.first(where: { $0.modelName == "SDXL-Draft" })

        let totalBucketCount = voAnalytics.resolutionBuckets.reduce(0) { $0 + $1.count }
        let totalFormatCount = voAnalytics.formatStats.reduce(0) { $0 + $1.count }
        let voMd = VaultOverviewEngine.renderVaultAuditMarkdownReport(projectName: voProj.name, analytics: voAnalytics)

        guard voAnalytics.totalAssets == 15,
              voAnalytics.healthScore.score >= 0 && voAnalytics.healthScore.score <= 100,
              voAnalytics.hygieneCheck(for: .lowResolution)?.count == 1,
              voAnalytics.hygieneCheck(for: .aspectOutliers)?.count == 1,
              voAnalytics.hygieneCheck(for: .untagged)?.count == 1,
              voAnalytics.hygieneCheck(for: .underTagged)?.count == 3,
              voAnalytics.hygieneCheck(for: .noCharacter)?.count == 1,
              voAnalytics.hygieneCheck(for: .noPrompt)?.count == 1,
              kiraReserve?.isLowReserve == false,
              vexReserve?.isLowReserve == true,
              voAnalytics.unassignedAssetIds.count == 1,
              !voAnalytics.unusedGemAssetIds.isEmpty,
              let exactCluster,
              exactCluster.hasExactPixelMatch,
              exactCluster.recommendedKeepAssetId == exactStoryCopy.id,
              exactCluster.protectedAssetIds.contains(exactStoryCopy.id),
              exactCluster.trashableAssets.map(\.id) == [exactUnusedCopy.id],
              let dhashCluster,
              dhashCluster.minHammingDistance == 3,
              voAnalytics.reclaimableDuplicateBytes == exactUnusedCopy.fileSize + dhash2.fileSize,
              voAnalytics.categoryCoverage.count == TagTaxonomy.categories.count,
              voAnalytics.unusedCustomTags.contains(where: { $0.name == "orphan_custom_tag_99" }),
              voAnalytics.tagMergeCandidates.contains(where: { $0.sourceTag == "close up" && $0.targetTag == "close-up" }),
              fluxModel?.inStoryCount == 2 && abs((fluxModel?.hitRatePercent ?? 0) - 100.0) < 0.01,
              sdxlModel?.inStoryCount == 0 && abs((sdxlModel?.hitRatePercent ?? -1)) < 0.01,
              totalBucketCount == voAnalytics.totalAssets,
              totalFormatCount == voAnalytics.totalAssets,
              voMd.contains("Vault Health & Status"),
              voMd.contains("Character Pool & Reserve"),
              voMd.contains("Visual & Pixel Duplicates"),
              voMd.contains("AI Models & Pipeline Telemetry"),
              !vexStoryAsset.id.isEmpty else {
            throw VerificationError.failed("Vault Overview analytics assertions failed")
        }

        // Duplicate cluster dismissal persistence round-trip
        try repo.setDuplicateClusterDismissed(projectId: voProj.id, clusterKey: dhashCluster.id, dismissed: true)
        let dismissedClusterSet = try repo.fetchDismissedDuplicateClusterKeys(projectId: voProj.id)
        let afterClusterDismiss = VaultOverviewEngine.buildAnalytics(
            assets: voAssets,
            characters: voChars,
            tags: voTags,
            healthReport: nil,
            dismissedDuplicateKeys: dismissedClusterSet,
            duplicateSensitivity: .balanced,
            thresholds: .default
        )
        guard dismissedClusterSet.contains(dhashCluster.id),
              afterClusterDismiss.dismissedDuplicateClusters.contains(where: { $0.id == dhashCluster.id }),
              !afterClusterDismiss.activeDuplicateClusters.contains(where: { $0.id == dhashCluster.id }) else {
            throw VerificationError.failed("Duplicate cluster dismissal SQLite round-trip failed")
        }

        // Safe custom tag merge ("close up" -> "close-up") + canonical preservation
        let mergeOutcome = try repo.mergeTag(sourceName: "close up", targetName: "close-up")
        let updatedCustomAsset = try repo.fetchAssets(projectId: voProj.id).first(where: { $0.id == customTagAsset.id })
        let tagsAfterMerge = try repo.fetchTags()
        guard mergeOutcome.affectedAssetIds == [customTagAsset.id],
              mergeOutcome.removedSourceTag,
              let updatedCustomAsset,
              updatedCustomAsset.tags.contains("close-up"),
              !updatedCustomAsset.tags.contains("close up"),
              !tagsAfterMerge.contains(where: { $0.name.caseInsensitiveCompare("close up") == .orderedSame }),
              tagsAfterMerge.contains(where: { $0.name.caseInsensitiveCompare("close-up") == .orderedSame }) else {
            throw VerificationError.failed("Tag merge SQLite round-trip failed")
        }

        // Delete unused custom tags (canonical preserved)
        let deletedUnusedCount = try repo.deleteUnusedCustomTags()
        let tagsAfterClean = try repo.fetchTags()
        guard deletedUnusedCount >= 1,
              !tagsAfterClean.contains(where: { $0.name == "orphan_custom_tag_99" }),
              tagsAfterClean.contains(where: { $0.name == "castle" && $0.category == "context" }) else {
            throw VerificationError.failed("deleteUnusedCustomTags failed")
        }

        print("[PASS] 21. Vault Overview Analytics, Duplicates, Tag Merge/Cleanup, Model Hit Rates & Report")

        // 22. Story Template Append (Non-Destructive) & Replace Verification
        let tplProj = try repo.createProject(name: "Template Append Test", volume: "Vol. 1")
        let builtIns = StoryTemplateCatalog.builtInTemplates()
        guard builtIns.count >= 2 else {
            throw VerificationError.failed("Expected at least 2 built-in templates")
        }
        let tplA = builtIns[0]
        let tplB = builtIns[1]

        let initialChapterIds = try repo.applyStoryTemplate(tplA, toProjectId: tplProj.id, append: false)
        let tplProjAsset = VaultAsset(
            id: UUID().uuidString,
            shortId: "tpl001",
            filename: "tpl_page_1.png",
            filePath: voFileURL.path,
            originalFilename: "tpl_page_1.png",
            originalSha256: "sha_tpl_1",
            currentSha256: "sha_tpl_1",
            pixelHash: "px.tpl.1",
            dhash: 0,
            width: 1400,
            height: 2100,
            fileSize: 95_000,
            fileExtension: "png",
            characterId: kira.id,
            projectId: tplProj.id,
            tags: ["standing"]
        )
        try repo.insertAsset(tplProjAsset)

        let tplInitialBeats = try repo.fetchBeats(projectId: tplProj.id)
        guard let firstTplChapterId = initialChapterIds.first,
              let firstTplBeat = tplInitialBeats.first(where: { $0.chapterId == firstTplChapterId }) else {
            throw VerificationError.failed("Missing starter beat in template A")
        }
        let tplPlacement = try repo.addPlacement(beatId: firstTplBeat.id, assetId: tplProjAsset.id, notes: "Keep this panel & note!")

        // Append template B at the bottom without removing existing chapters/placements
        let appendedIds = try repo.applyStoryTemplate(tplB, toProjectId: tplProj.id, append: true)
        let chaptersAfterAppend = try repo.fetchChapters(projectId: tplProj.id)
        let placementsAfterAppend = try repo.fetchPlacements(projectId: tplProj.id)
        let appendedIdSet = Set(appendedIds)

        guard initialChapterIds.count == tplA.sections.count,
              appendedIds.count == tplB.sections.count,
              chaptersAfterAppend.count == tplA.sections.count + tplB.sections.count,
              placementsAfterAppend.count == 1,
              placementsAfterAppend[0].id == tplPlacement.id,
              placementsAfterAppend[0].notes == "Keep this panel & note!",
              chaptersAfterAppend.prefix(tplA.sections.count).allSatisfy({ !appendedIdSet.contains($0.id) }),
              chaptersAfterAppend.suffix(tplB.sections.count).allSatisfy({ appendedIdSet.contains($0.id) }),
              chaptersAfterAppend.suffix(tplB.sections.count).allSatisfy({ $0.sortOrder >= tplA.sections.count }) else {
            throw VerificationError.failed("Template append check failed")
        }

        // Replace with template B -> wipes prior chapters/placements, keeps Vault assets intact
        _ = try repo.applyStoryTemplate(tplB, toProjectId: tplProj.id, append: false)
        let chaptersAfterReplace = try repo.fetchChapters(projectId: tplProj.id)
        let placementsAfterReplace = try repo.fetchPlacements(projectId: tplProj.id)
        let assetsAfterReplace = try repo.fetchAssets(projectId: tplProj.id)
        guard chaptersAfterReplace.count == tplB.sections.count,
              placementsAfterReplace.isEmpty,
              assetsAfterReplace.contains(where: { $0.id == tplProjAsset.id }) else {
            throw VerificationError.failed("Template replace check failed")
        }

        print("[PASS] 22. Story Template Append (Non-Destructive) & Replace Verification")

        // 23. Camera Angle & Format Taxonomy + Character Tag Quotas Engine & Persistence
        var qTags = VaultRepository.toggleTag("close-up", in: [])
        qTags = VaultRepository.toggleTag("low angle", in: qTags)
        qTags = VaultRepository.toggleTag("splash page", in: qTags)
        guard Set(qTags.map { $0.lowercased() }) == Set(["close-up", "low angle", "splash page"]) else {
            throw VerificationError.failed("camera, camera_angle, and format should combine independently")
        }
        qTags = VaultRepository.toggleTag("high angle", in: qTags)
        qTags = VaultRepository.toggleTag("full page", in: qTags)
        guard Set(qTags.map { $0.lowercased() }) == Set(["close-up", "high angle", "full page"]) else {
            throw VerificationError.failed("camera_angle / format single-select exclusion failed")
        }

        let quotaProj = try repo.createProject(name: "Quota Test Project", volume: "Vol. 1")
        let novaChar = try repo.createCharacter(projectId: quotaProj.id, name: "Nova")
        let kaiChar = try repo.createCharacter(projectId: quotaProj.id, name: "Kai")
        let quotaCh = try repo.createChapter(projectId: quotaProj.id, title: "Ch 1")
        let quotaBeat = try repo.createBeat(chapterId: quotaCh.id, title: "Beat 1", targetPages: 4)

        let qAssetStory = VaultAsset(
            id: UUID().uuidString,
            shortId: "q00001",
            filename: "q_story.png",
            filePath: voFileURL.path,
            originalFilename: "q_story.png",
            originalSha256: "sha_q1",
            currentSha256: "sha_q1",
            pixelHash: "px.q1",
            dhash: 0,
            width: 1400,
            height: 2100,
            fileSize: 100_000,
            fileExtension: "png",
            characterId: novaChar.id,
            secondaryCharacterIds: [kaiChar.id],
            projectId: quotaProj.id,
            tags: ["standing", "low angle", "splash page"]
        )
        let qAssetUnused = VaultAsset(
            id: UUID().uuidString,
            shortId: "q00002",
            filename: "q_unused.png",
            filePath: voFileURL.path,
            originalFilename: "q_unused.png",
            originalSha256: "sha_q2",
            currentSha256: "sha_q2",
            pixelHash: "px.q2",
            dhash: 0,
            width: 1400,
            height: 2100,
            fileSize: 90_000,
            fileExtension: "png",
            characterId: novaChar.id,
            projectId: quotaProj.id,
            tags: ["standing"]
        )
        try repo.insertAsset(qAssetStory)
        try repo.insertAsset(qAssetUnused)
        _ = try repo.addPlacement(beatId: quotaBeat.id, assetId: qAssetStory.id)

        try repo.batchSetCharacterTagQuotas(
            projectId: quotaProj.id,
            characterIds: [novaChar.id],
            tagCounts: [
                ("standing", 3),
                ("low angle", 1),
                ("splash page", 2)
            ]
        )
        try repo.setCharacterTagQuota(projectId: quotaProj.id, characterId: kaiChar.id, tagName: "low angle", requiredCount: 2)

        let qFetchedAssets = try repo.fetchAssets(projectId: quotaProj.id)
        let qFetchedChars = try repo.fetchCharacters(projectId: quotaProj.id)
        let qFetchedQuotas = try repo.fetchCharacterTagQuotas(projectId: quotaProj.id)
        let qCatMap = Dictionary(
            (try repo.fetchTags()).map { ($0.name.lowercased(), $0.category) },
            uniquingKeysWith: { first, _ in first }
        )

        let qReportAll = CharacterQuotaEngine.buildReport(
            characters: qFetchedChars,
            assets: qFetchedAssets,
            quotas: qFetchedQuotas,
            tagCategoryMap: qCatMap,
            scope: .allVault,
            leadOnly: false
        )
        let qReportStory = CharacterQuotaEngine.buildReport(
            characters: qFetchedChars,
            assets: qFetchedAssets,
            quotas: qFetchedQuotas,
            tagCategoryMap: qCatMap,
            scope: .inStory,
            leadOnly: false
        )
        let qReportLeadOnly = CharacterQuotaEngine.buildReport(
            characters: qFetchedChars,
            assets: qFetchedAssets,
            quotas: qFetchedQuotas,
            tagCategoryMap: qCatMap,
            scope: .allVault,
            leadOnly: true
        )

        let shotListText = CharacterQuotaEngine.renderMissingShotList(projectName: quotaProj.name, report: qReportAll)
        let quotaMdText = CharacterQuotaEngine.renderQuotaMarkdownReport(projectName: quotaProj.name, report: qReportAll)

        guard qReportAll.activeCategories.map(\.categoryId) == ["pose", "camera_angle", "format"],
              qReportAll.status(characterId: novaChar.id, tagName: "standing")?.existingCount == 2,
              qReportAll.status(characterId: novaChar.id, tagName: "low angle")?.existingCount == 1,
              qReportAll.status(characterId: novaChar.id, tagName: "low angle")?.isMet == true,
              qReportAll.status(characterId: novaChar.id, tagName: "splash page")?.existingCount == 1,
              qReportAll.status(characterId: kaiChar.id, tagName: "low angle")?.existingCount == 1,
              qReportStory.status(characterId: novaChar.id, tagName: "standing")?.existingCount == 1,
              qReportLeadOnly.status(characterId: kaiChar.id, tagName: "low angle")?.existingCount == 0,
              shotListText.contains("standing"),
              quotaMdText.contains("# Character Tag Quotas Report") else {
            throw VerificationError.failed("Character Tag Quotas engine assertions failed")
        }

        // Removing a quota via count 0 hides its category mini-tab
        try repo.setCharacterTagQuota(projectId: quotaProj.id, characterId: novaChar.id, tagName: "splash page", requiredCount: 0)
        let afterRemoveQuotas = try repo.fetchCharacterTagQuotas(projectId: quotaProj.id)
        let afterRemoveReport = CharacterQuotaEngine.buildReport(
            characters: qFetchedChars,
            assets: qFetchedAssets,
            quotas: afterRemoveQuotas,
            tagCategoryMap: qCatMap
        )
        guard afterRemoveReport.activeCategories.map(\.categoryId) == ["pose", "camera_angle"] else {
            throw VerificationError.failed("Removing last format quota should hide format category mini-tab")
        }

        // Copy quotas & test mergeTag quota preservation
        _ = try repo.ensureTag(name: "kicking punch custom", category: "custom")
        try repo.setCharacterTagQuota(projectId: quotaProj.id, characterId: novaChar.id, tagName: "kicking punch custom", requiredCount: 4)
        _ = try repo.mergeTag(sourceName: "kicking punch custom", targetName: "kicking")
        let copiedCount = try repo.copyCharacterTagQuotas(
            projectId: quotaProj.id,
            fromCharacterId: novaChar.id,
            toCharacterIds: [kaiChar.id],
            replaceExisting: true
        )
        let finalQuotas = try repo.fetchCharacterTagQuotas(projectId: quotaProj.id)
        guard copiedCount >= 3,
              finalQuotas.contains(where: { $0.characterId == kaiChar.id && $0.tagName == "kicking" && $0.requiredCount == 4 }) else {
            throw VerificationError.failed("Copy/merge character tag quotas failed")
        }

        print("[PASS] 23. Camera Angle & Format Taxonomy + Character Tag Quotas Engine & Persistence")

        // 24. Story Template Required Cast Validation, Story Quotas Engine & Custom Template Persistence
        let sqProj = try repo.createProject(name: "Farm Story Quota Test", volume: "Vol. 1")
        _ = try repo.ensureTag(name: "farmhouse interior", category: "context")

        // Shorthand requiredCharacters + v1.1.0 quotas JSON
        let sqRawJSON = """
        {
          "format": "omnivault.story-template",
          "schemaVersion": "1.1.0",
          "template": {
            "id": "farm-fable-v1",
            "name": "Farm Fable (5 Cast + Quotas)",
            "description": "Tests required cast matching and placed-only story quotas.",
            "recommendedPageCount": 20
          },
          "requiredCharacters": [
            { "key": "cow", "name": "Cow" },
            "Pig",
            { "key": "wolf", "species": "Wolf" },
            { "key": "fox", "name": "Fox", "species": "Fox" },
            { "key": "sheep", "species": "Sheep" }
          ],
          "storyQuotas": [
            { "tag": "splash page", "requiredCount": 1 },
            { "character": "cow", "requiredCount": 2 },
            { "character": "wolf", "requiredCount": 1, "leadOnly": true },
            { "character": "cow", "tag": "angry", "requiredCount": 1 },
            { "tag": "farmhouse interior", "requiredCount": 1 }
          ],
          "sections": [
            {
              "id": "sq-ch-1",
              "name": "Chapter 1: Meadow",
              "order": 1,
              "color": "#789BC8",
              "purpose": "Open",
              "allocation": { "fixedPages": 10 },
              "quotas": [
                { "tag": "splash page", "requiredCount": 1 },
                { "character": "pig", "requiredCount": 1 }
              ],
              "beats": [
                { "id": "sq-b1", "name": "Beat 1", "description": "Opening" }
              ]
            },
            {
              "id": "sq-ch-2",
              "name": "Chapter 2: Barn",
              "order": 2,
              "color": "#A52338",
              "purpose": "Climax",
              "allocation": { "fixedPages": 10 },
              "quotas": [
                { "character": "fox", "tag": "close-up", "requiredCount": 1 }
              ],
              "beats": [
                { "id": "sq-b2", "name": "Beat 2", "description": "Climax" }
              ]
            }
          ]
        }
        """
        let sqJsonURL = tempRoot.appendingPathComponent("farm-fable.json")
        try sqRawJSON.data(using: .utf8)!.write(to: sqJsonURL)
        let sqDoc = try StoryTemplateCatalog.parseJSON(url: sqJsonURL)
        let sqKnownTags = try repo.fetchTags()

        // Create only 3 of 5 characters -> must hard-block import/apply
        let sqBella = try repo.createCharacter(projectId: sqProj.id, name: "Bella", species: "Cow", role: "Lead")
        let sqPorky = try repo.createCharacter(projectId: sqProj.id, name: "Pig", species: "Pig", role: "Support")
        let sqLuna = try repo.createCharacter(projectId: sqProj.id, name: "Luna", species: "Wolf", role: "Antagonist")
        let blockedCastReport = StoryTemplateValidationEngine.validate(
            template: sqDoc,
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            knownTags: sqKnownTags
        )
        guard blockedCastReport.hasHardErrors,
              blockedCastReport.missingOrInsufficientCount == 2,
              !blockedCastReport.canImportOrApplyDirectly else {
            throw VerificationError.failed("Missing cast validation should strictly block template")
        }

        // Duplicate species ambiguity test (add 2nd Wolf Rex) + complete cast
        let sqRex = try repo.createCharacter(projectId: sqProj.id, name: "Rex", species: "Wolf", role: "Antagonist 2")
        let sqRusty = try repo.createCharacter(projectId: sqProj.id, name: "Rusty", species: "Fox", role: "Trickster")
        let sqWoolly = try repo.createCharacter(projectId: sqProj.id, name: "Woolly", species: "Sheep", role: "Witness")
        let ambiguousReport = StoryTemplateValidationEngine.validate(
            template: sqDoc,
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            knownTags: sqKnownTags
        )
        guard !ambiguousReport.hasHardErrors,
              ambiguousReport.needsDisambiguation,
              ambiguousReport.ambiguousCharacterCount == 1,
              ambiguousReport.characterResults.first(where: { $0.slot.key == "wolf" })?.candidates.count == 2,
              ambiguousReport.autoCharacterMapping["cow"] == sqBella.id,
              ambiguousReport.autoCharacterMapping["pig"] == sqPorky.id,
              ambiguousReport.autoCharacterMapping["fox"] == sqRusty.id,
              ambiguousReport.autoCharacterMapping["sheep"] == sqWoolly.id else {
            throw VerificationError.failed("Species disambiguation or symmetric Name-or-Species matching failed")
        }

        // Exact Name priority over Species & 1:1 distinctness failure check
        let sqNamedWolf = try repo.createCharacter(projectId: sqProj.id, name: "Wolf", species: "", role: "Named Wolf")
        var sqNamePriorityDoc = sqDoc
        sqNamePriorityDoc.requiredCharacters = [
            StoryTemplateRequiredCharacter(key: "wolf", name: "Wolf", species: "Wolf")
        ]
        sqNamePriorityDoc.storyQuotas = nil
        sqNamePriorityDoc.sections[0].quotas = nil
        sqNamePriorityDoc.sections[1].quotas = nil
        let namePriorityReport = StoryTemplateValidationEngine.validate(
            template: sqNamePriorityDoc,
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            knownTags: sqKnownTags
        )
        guard !namePriorityReport.hasHardErrors,
              !namePriorityReport.needsDisambiguation,
              namePriorityReport.autoCharacterMapping["wolf"] == sqNamedWolf.id else {
            throw VerificationError.failed("Exact Name priority over Species matching failed")
        }

        var sqDupePigDoc = sqDoc
        sqDupePigDoc.requiredCharacters = [
            StoryTemplateRequiredCharacter(key: "pig1", name: "Pig", species: "Pig"),
            StoryTemplateRequiredCharacter(key: "pig2", species: "Pig")
        ]
        sqDupePigDoc.storyQuotas = nil
        sqDupePigDoc.sections[0].quotas = nil
        sqDupePigDoc.sections[1].quotas = nil
        let distinctFailReport = StoryTemplateValidationEngine.validate(
            template: sqDupePigDoc,
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            knownTags: sqKnownTags
        )
        guard distinctFailReport.hasHardErrors,
              distinctFailReport.characterResults.contains(where: { $0.matchKind == .insufficientDistinct }) else {
            throw VerificationError.failed("1:1 distinct cast enforcement failed")
        }

        // Strict unknown tag rejection with closest typo suggestion
        var sqBadTagDoc = sqDoc
        sqBadTagDoc.storyQuotas = [StoryTemplateQuotaRule(tag: "splsh page", requiredCount: 2)]
        let badTagReport = StoryTemplateValidationEngine.validate(
            template: sqBadTagDoc,
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            knownTags: sqKnownTags
        )
        guard badTagReport.hasHardErrors,
              badTagReport.tagIssues.count == 1,
              badTagReport.tagIssues[0].suggestions.contains("splash page") else {
            throw VerificationError.failed("Unknown tag strict validation / typo suggestion failed")
        }

        // Apply with disambiguated mapping (remove temporary named Wolf first or resolve explicitly) -> verify story_quotas created & character_tag_quotas untouched
        try repo.deleteCharacter(id: sqNamedWolf.id)
        var resolvedMap = ambiguousReport.autoCharacterMapping
        resolvedMap["wolf"] = sqLuna.id
        let sqInsertedChIds = try repo.applyStoryTemplate(
            sqDoc,
            toProjectId: sqProj.id,
            append: false,
            resolvedCharacterMap: resolvedMap,
            resolvedTagMap: ambiguousReport.resolvedTagMap
        )
        let sqQuotasAfterApply = try repo.fetchStoryQuotas(projectId: sqProj.id)
        let sqCharQuotasCheck = try repo.fetchCharacterTagQuotas(projectId: sqProj.id)
        guard sqInsertedChIds.count == 2,
              sqQuotasAfterApply.count == 8,
              sqCharQuotasCheck.isEmpty else {
            throw VerificationError.failed("Applying template should populate 8 story_quotas and leave character_tag_quotas empty")
        }

        // Insert unplaced Vault asset matching Cow + angry + splash page -> MUST count as 0 in Story Quotas!
        let sqUnplacedAsset = VaultAsset(
            id: UUID().uuidString,
            shortId: "sq01",
            filename: "sq_unplaced.png",
            filePath: pngURL.path,
            originalFilename: "sq_unplaced.png",
            originalSha256: "sha_sq_unplaced",
            currentSha256: "sha_sq_unplaced",
            pixelHash: "px.sq.1",
            dhash: 0,
            width: 1200,
            height: 1800,
            fileSize: 80_000,
            fileExtension: "png",
            characterId: sqBella.id,
            projectId: sqProj.id,
            tags: ["splash page", "angry", "farmhouse interior"]
        )
        try repo.insertAsset(sqUnplacedAsset)

        let sqCatMap = Dictionary(uniqueKeysWithValues: sqKnownTags.map { ($0.name.lowercased(), $0.category) })
        let unplacedReport = StoryQuotaEngine.buildReport(
            chapters: try repo.fetchChapters(projectId: sqProj.id),
            beats: try repo.fetchBeats(projectId: sqProj.id),
            placements: try repo.fetchPlacements(projectId: sqProj.id),
            assets: try repo.fetchAssets(projectId: sqProj.id),
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            quotas: sqQuotasAfterApply,
            tagCategoryMap: sqCatMap
        )
        guard unplacedReport.placedPageCount == 0,
              unplacedReport.metQuotas == 0,
              unplacedReport.storyWideItems.allSatisfy({ $0.placedCount == 0 }),
              unplacedReport.storyWideItems.first(where: { $0.quota.tagName == "splash page" })?.unusedVaultCandidateIds == [sqUnplacedAsset.id] else {
            throw VerificationError.failed("Unplaced Vault assets must NEVER count toward Story Quotas")
        }

        // Place pages into Ch 1 (Bella lead + Luna Co-Star, splash page, angry, farmhouse interior) & test multi-count + leadOnly
        let sqPlacedLead = VaultAsset(
            id: UUID().uuidString,
            shortId: "sq02",
            filename: "sq_placed_1.png",
            filePath: pngURL.path,
            originalFilename: "sq_placed_1.png",
            originalSha256: "sha_sq_p1",
            currentSha256: "sha_sq_p1",
            pixelHash: "px.sq.2",
            dhash: 0,
            width: 1200,
            height: 1800,
            fileSize: 82_000,
            fileExtension: "png",
            characterId: sqBella.id,
            secondaryCharacterIds: [sqLuna.id, sqPorky.id],
            projectId: sqProj.id,
            tags: ["splash page", "angry", "farmhouse interior"]
        )
        let sqPlacedFox = VaultAsset(
            id: UUID().uuidString,
            shortId: "sq03",
            filename: "sq_placed_2.png",
            filePath: pngURL.path,
            originalFilename: "sq_placed_2.png",
            originalSha256: "sha_sq_p2",
            currentSha256: "sha_sq_p2",
            pixelHash: "px.sq.3",
            dhash: 0,
            width: 1200,
            height: 1800,
            fileSize: 84_000,
            fileExtension: "png",
            characterId: sqRusty.id,
            projectId: sqProj.id,
            tags: ["close-up"]
        )
        try repo.insertAsset(sqPlacedLead)
        try repo.insertAsset(sqPlacedFox)

        let sqBeats = try repo.fetchBeats(projectId: sqProj.id)
        guard let sqCh1Beat = sqBeats.first(where: { $0.chapterId == sqInsertedChIds[0] }),
              let sqCh2Beat = sqBeats.first(where: { $0.chapterId == sqInsertedChIds[1] }) else {
            throw VerificationError.failed("Missing beats for Story Quota chapters")
        }
        _ = try repo.addPlacement(beatId: sqCh1Beat.id, assetId: sqPlacedLead.id)
        _ = try repo.addPlacement(beatId: sqCh2Beat.id, assetId: sqPlacedFox.id)

        let liveQuotaReport = StoryQuotaEngine.buildReport(
            chapters: try repo.fetchChapters(projectId: sqProj.id),
            beats: sqBeats,
            placements: try repo.fetchPlacements(projectId: sqProj.id),
            assets: try repo.fetchAssets(projectId: sqProj.id),
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            quotas: sqQuotasAfterApply,
            tagCategoryMap: sqCatMap
        )
        let bellaGlobal = liveQuotaReport.storyWideItems.first(where: { $0.character?.id == sqBella.id && $0.quota.tagName == nil })
        let wolfLeadGlobal = liveQuotaReport.storyWideItems.first(where: { $0.character?.id == sqLuna.id && $0.quota.leadOnly })
        let bellaAngry = liveQuotaReport.storyWideItems.first(where: { $0.character?.id == sqBella.id && $0.quota.tagName == "angry" })
        let ch1Splash = liveQuotaReport.chapterGroups.first(where: { $0.chapter.id == sqInsertedChIds[0] })?.items.first(where: { $0.quota.tagName == "splash page" })
        let ch2Fox = liveQuotaReport.chapterGroups.first(where: { $0.chapter.id == sqInsertedChIds[1] })?.items.first(where: { $0.character?.id == sqRusty.id && $0.quota.tagName == "close-up" })

        // Unplaced sqUnplacedAsset must NOT bump Bella above 1; Luna as Co-Star must count 0 for leadOnly=true
        guard liveQuotaReport.placedPageCount == 2,
              bellaGlobal?.placedCount == 1,
              bellaGlobal?.isMet == false,
              wolfLeadGlobal?.placedCount == 0,
              bellaAngry?.placedCount == 1,
              bellaAngry?.isMet == true,
              ch1Splash?.placedCount == 1,
              ch1Splash?.isMet == true,
              ch2Fox?.placedCount == 1,
              ch2Fox?.isMet == true,
              sqRex.id != sqLuna.id else {
            throw VerificationError.failed("Live Story Quota evaluation failed (placed-only / multi-count / leadOnly / chapter scoping)")
        }

        // Append template -> sums Story-Wide quotas & creates separate Chapter-scoped quotas on appended chapters
        let appendedSqChapters = try repo.applyStoryTemplate(
            sqDoc,
            toProjectId: sqProj.id,
            append: true,
            resolvedCharacterMap: resolvedMap,
            resolvedTagMap: ambiguousReport.resolvedTagMap
        )
        let quotasAfterAppend = try repo.fetchStoryQuotas(projectId: sqProj.id)
        let summedSplash = quotasAfterAppend.first(where: { $0.chapterId == nil && $0.characterId == nil && $0.tagName == "splash page" })
        let appendedCh2Fox = quotasAfterAppend.first(where: { $0.chapterId == appendedSqChapters[1] && $0.characterId == sqRusty.id })
        guard appendedSqChapters.count == 2,
              summedSplash?.requiredCount == 2,
              appendedCh2Fox?.requiredCount == 1,
              quotasAfterAppend.count == 11 else {
            throw VerificationError.failed("Appending template should sum story-wide quotas and attach chapter quotas to new chapters")
        }

        // Cascade cleanup & mergeTag migration on story_quotas
        _ = try repo.ensureTag(name: "temp custom delete tag", category: "custom")
        _ = try repo.upsertStoryQuota(projectId: sqProj.id, tagName: "temp custom delete tag", requiredCount: 3)
        try repo.deleteTag(name: "temp custom delete tag")
        _ = try repo.mergeTag(sourceName: "farmhouse interior", targetName: "full page")
        try repo.deleteChapter(id: appendedSqChapters[0])
        try repo.deleteCharacter(id: sqRusty.id)
        let quotasAfterCascades = try repo.fetchStoryQuotas(projectId: sqProj.id)
        guard quotasAfterCascades.contains(where: { $0.tagName == "full page" && $0.requiredCount == 2 }),
              !quotasAfterCascades.contains(where: { $0.tagName == "temp custom delete tag" }),
              !quotasAfterCascades.contains(where: { $0.tagName == "farmhouse interior" }),
              !quotasAfterCascades.contains(where: { $0.chapterId == appendedSqChapters[0] }),
              !quotasAfterCascades.contains(where: { $0.characterId == sqRusty.id }) else {
            throw VerificationError.failed("Story quota mergeTag or cascade delete failed")
        }

        // Replace template -> clears previous story quotas cleanly
        let sqSimpleDoc = StoryTemplateCatalog.builtInTemplates()[0]
        _ = try repo.applyStoryTemplate(sqSimpleDoc, toProjectId: sqProj.id, append: false)
        guard try repo.fetchStoryQuotas(projectId: sqProj.id).isEmpty else {
            throw VerificationError.failed("Replacing story with quota-free template must clear prior story quotas")
        }

        // Custom template disk persistence & project export round-trip
        let customTplDir = tempRoot.appendingPathComponent("CustomStoryTemplates", isDirectory: true)
        _ = try StoryTemplateCatalog.saveCustomTemplate(sqDoc, to: customTplDir)
        let loadedCustoms = StoryTemplateCatalog.loadPersistedCustomTemplates(from: customTplDir)
        let exportedDoc = StoryTemplateCatalog.buildTemplateFromProject(
            projectName: sqProj.name,
            chapters: try repo.fetchChapters(projectId: sqProj.id),
            beats: try repo.fetchBeats(projectId: sqProj.id),
            characters: try repo.fetchCharacters(projectId: sqProj.id),
            storyQuotas: [
                StoryQuota(projectId: sqProj.id, characterId: sqBella.id, tagName: "angry", requiredCount: 2, leadOnly: true)
            ]
        )
        let exportURL = tempRoot.appendingPathComponent("exported-story-template.json")
        try StoryTemplateCatalog.exportTemplateJSON(exportedDoc, to: exportURL)
        let reparsedExport = try StoryTemplateCatalog.parseJSON(url: exportURL)
        try StoryTemplateCatalog.deleteCustomTemplate(id: sqDoc.id, from: customTplDir)
        let loadedAfterDelete = StoryTemplateCatalog.loadPersistedCustomTemplates(from: customTplDir)

        guard loadedCustoms.count == 1,
              loadedCustoms[0].id == sqDoc.id,
              loadedAfterDelete.isEmpty,
              reparsedExport.requiredCharacterCount == 1,
              reparsedExport.storyQuotas?.first?.leadOnly == true,
              reparsedExport.storyQuotas?.first?.tag == "angry" else {
            throw VerificationError.failed("Custom template persistence or project JSON export round-trip failed")
        }

        print("[PASS] 24. Story Template Required Cast Validation, Story Quotas Engine & Custom Template Persistence")

        // 25. Objects & Props Category (Multi-Select), AutoTagger Synonyms, Template customTags & v1.1 Sample JSON
        var objTags = VaultRepository.toggleTag("burger", in: [])
        objTags = VaultRepository.toggleTag("machine", in: objTags)
        objTags = VaultRepository.toggleTag("tubes", in: objTags)
        objTags = VaultRepository.toggleTag("cables", in: objTags)
        objTags = VaultRepository.toggleTag("bench", in: objTags)
        guard Set(objTags) == Set(["burger", "machine", "tubes", "cables", "bench"]),
              CharacterQuotaEngine.shortTabTitle(forCategoryId: "objects", fallbackDisplayName: "Objects & Props") == "Objects" else {
            throw VerificationError.failed("Objects & Props multi-select or shortTabTitle check failed")
        }

        let allTagsForObj = try repo.fetchTags()
        let objAutoMatch = SmartAutoTagger.analyze(
            prompt: "cow eating cheeseburger sitting on wooden bench beside factory machine with rubber tubes and power cables",
            filename: "cafeteria_test.png",
            existingTags: [],
            existingCharacterId: nil,
            availableTags: allTagsForObj,
            characters: [],
            maxMultiSelectTags: 12
        )
        guard objAutoMatch.matchedTags.contains("burger"),
              objAutoMatch.matchedTags.contains("bench"),
              objAutoMatch.matchedTags.contains("machine"),
              objAutoMatch.matchedTags.contains("tubes"),
              objAutoMatch.matchedTags.contains("cables") else {
            throw VerificationError.failed("SmartAutoTagger Objects & Props detection failed (got \(objAutoMatch.matchedTags))")
        }

        // Sample v1.1.0 JSON round-trip check
        let sampleDoc = StoryTemplateCatalog.sampleQuotaTemplateDocument()
        let sampleJSONString = StoryTemplateCatalog.sampleQuotaTemplateJSONString()
        let sampleFileURL = tempRoot.appendingPathComponent("sample_v1_1.json")
        try sampleJSONString.data(using: .utf8)!.write(to: sampleFileURL)
        let parsedSampleDoc = try StoryTemplateCatalog.parseJSON(url: sampleFileURL)
        guard parsedSampleDoc.id == sampleDoc.id,
              parsedSampleDoc.template.recommendedPageCount == 200,
              parsedSampleDoc.requiredCharacterCount == 3,
              parsedSampleDoc.customTags?.contains(where: { $0.name == "bureaucratic stamp" && $0.category == "objects" }) == true,
              parsedSampleDoc.storyQuotas?.contains(where: { $0.tag == "machine" && $0.requiredCount == 12 }) == true else {
            throw VerificationError.failed("Sample v1.1.0 template round-trip check failed")
        }

        // CustomTags in template JSON (shorthand string + category object) auto-create on apply while undeclared unknown tags stay blocked
        let customTagProj = try repo.createProject(name: "Template CustomTags Test", volume: "Vol. 1")
        let customTagJSON = """
        {
          "format": "omnivault.story-template",
          "schemaVersion": "1.1.0",
          "template": {
            "id": "custom-tags-test",
            "name": "Custom Tags Template",
            "description": "Verifies declared customTags pass validation and persist to SQLite."
          },
          "customTags": [
            "pneumatic chute",
            { "name": "inspector visor", "category": "clothing" }
          ],
          "storyQuotas": [
            { "tag": "pneumatic chute", "requiredCount": 3 },
            { "tag": "inspector visor", "requiredCount": 2 }
          ],
          "sections": [
            {
              "id": "ct-ch1",
              "name": "Chapter 1",
              "order": 1,
              "color": "#789BC8",
              "purpose": "Test",
              "allocation": { "fixedPages": 12 }
            }
          ]
        }
        """
        let customTagURL = tempRoot.appendingPathComponent("custom_tags_template.json")
        try customTagJSON.data(using: .utf8)!.write(to: customTagURL)
        let customTagDoc = try StoryTemplateCatalog.parseJSON(url: customTagURL)
        let customTagReport = StoryTemplateValidationEngine.validate(
            template: customTagDoc,
            characters: [],
            knownTags: try repo.fetchTags()
        )
        guard !customTagReport.hasHardErrors,
              customTagReport.declaredNewCustomTags.count == 2 else {
            throw VerificationError.failed("Declared template customTags validation failed")
        }

        // Undeclared unknown tag alongside declared customTags must still block
        var undeclaredBadDoc = customTagDoc
        undeclaredBadDoc.storyQuotas?.append(StoryTemplateQuotaRule(tag: "undeclared typo tag", requiredCount: 1))
        let undeclaredReport = StoryTemplateValidationEngine.validate(
            template: undeclaredBadDoc,
            characters: [],
            knownTags: try repo.fetchTags()
        )
        guard undeclaredReport.hasHardErrors,
              undeclaredReport.tagIssues.count == 1,
              undeclaredReport.tagIssues[0].rawTagName == "undeclared typo tag" else {
            throw VerificationError.failed("Undeclared unknown tag should remain strictly blocked")
        }

        // Apply customTagDoc -> persists customTags into SQLite tags table + writes story_quotas
        _ = try repo.applyStoryTemplate(
            customTagDoc,
            toProjectId: customTagProj.id,
            append: false,
            resolvedCharacterMap: customTagReport.autoCharacterMapping,
            resolvedTagMap: customTagReport.resolvedTagMap
        )
        let dbTagsAfterApply = try repo.fetchTags()
        let quotasAfterCustomApply = try repo.fetchStoryQuotas(projectId: customTagProj.id)
        guard dbTagsAfterApply.contains(where: { $0.name == "pneumatic chute" && $0.category == "custom" }),
              dbTagsAfterApply.contains(where: { $0.name == "inspector visor" && $0.category == "clothing" }),
              quotasAfterCustomApply.count == 2 else {
            throw VerificationError.failed("Applying template with customTags failed to persist tags or quotas")
        }

        print("[PASS] 25. Objects & Props Category (Multi-Select), AutoTagger Synonyms, Template customTags & v1.1 Sample JSON")

        // 26. Settings Storage Maintenance: Thumbnail Cache Stats/Clear & Database VACUUM Optimization
        let cacheTestDir = tempRoot.appendingPathComponent("ThumbCacheVerify", isDirectory: true)
        try FileManager.default.createDirectory(at: cacheTestDir, withIntermediateDirectories: true)
        let isolatedCache = ThumbnailCache(cacheDirectory: cacheTestDir)
        let dummyJpg = cacheTestDir.appendingPathComponent("thumb1.jpg")
        let dummySig = cacheTestDir.appendingPathComponent("thumb1.sig")
        try Data(repeating: 0xAB, count: 2048).write(to: dummyJpg)
        try Data("sig_test".utf8).write(to: dummySig)

        let beforeCacheStats = isolatedCache.computeDiskStats()
        let clearedCacheStats = isolatedCache.clearAll()
        let afterCacheStats = isolatedCache.computeDiskStats()
        guard beforeCacheStats.thumbnailCount == 1,
              beforeCacheStats.fileCount == 2,
              beforeCacheStats.totalBytes >= 2048,
              clearedCacheStats.fileCount == 2,
              afterCacheStats.fileCount == 0,
              afterCacheStats.totalBytes == 0 else {
            throw VerificationError.failed("ThumbnailCache computeDiskStats / clearAll verification failed")
        }

        let dbStatsBefore = repo.databaseStorageStats()
        let vacuumRes = try repo.optimizeDatabase()
        let dbStatsAfter = repo.databaseStorageStats()
        let projectsPostVacuum = try repo.fetchProjects()
        guard dbStatsBefore.totalBytes > 0,
              vacuumRes.beforeBytes > 0,
              vacuumRes.afterBytes > 0,
              dbStatsAfter.totalBytes == vacuumRes.afterBytes,
              !projectsPostVacuum.isEmpty else {
            throw VerificationError.failed("Database storage stats / optimizeDatabase VACUUM verification failed")
        }

        print("[PASS] 26. Settings Storage Maintenance: Thumbnail Cache Stats/Clear & Database VACUUM Optimization")

        // 27. Publication Planner, Lettering Tracking, Cover/Spine Print Specs & Export History
        let p27Project = try repo.createProject(name: "Planner Verify Book", volume: "Vol. 02")
        let p27Ch1 = try repo.createChapter(projectId: p27Project.id, title: "Act 1", targetPages: 100)
        let p27Ch2 = try repo.createChapter(projectId: p27Project.id, title: "Act 2", targetPages: 100)
        let p27Beats = try repo.fetchBeats(projectId: p27Project.id)
        guard let p27Beat1 = p27Beats.first(where: { $0.chapterId == p27Ch1.id }) else {
            throw VerificationError.failed("Check 27 beat missing")
        }

        let plannerDummyPageURL = tempRoot.appendingPathComponent("planner_page.png")
        try writePlainPNG(at: plannerDummyPageURL, width: 64, height: 64)
        let readyTagName = WorkflowStage.ready.tag

        for i in 0..<100 {
            let aid = UUID().uuidString
            let asset = VaultAsset(
                id: aid,
                shortId: String(aid.prefix(4)).lowercased(),
                filename: "p27_placed_\(i).png",
                filePath: plannerDummyPageURL.path,
                originalFilename: "p27_placed_\(i).png",
                originalSha256: "orig_\(aid)",
                currentSha256: "curr_\(aid)",
                pixelHash: "pix_\(aid)",
                dhash: UInt64(i),
                width: 1600,
                height: 2400,
                fileSize: 1024,
                fileExtension: "png",
                projectId: p27Project.id,
                tags: [readyTagName]
            )
            try repo.insertAsset(asset)
            try repo.addPlacement(beatId: p27Beat1.id, assetId: aid)
        }

        // Unplaced Finished ✓ Vault images must show only as hint and NOT reduce missing art pages
        for i in 0..<15 {
            let aid = UUID().uuidString
            let asset = VaultAsset(
                id: aid,
                shortId: String(aid.prefix(4)).lowercased(),
                filename: "p27_unplaced_\(i).png",
                filePath: plannerDummyPageURL.path,
                originalFilename: "p27_unplaced_\(i).png",
                originalSha256: "orig_u_\(aid)",
                currentSha256: "curr_u_\(aid)",
                pixelHash: "pix_u_\(aid)",
                dhash: UInt64(i + 1000),
                width: 1600,
                height: 2400,
                fileSize: 1024,
                fileExtension: "png",
                projectId: p27Project.id,
                tags: [readyTagName]
            )
            try repo.insertAsset(asset)
        }

        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        // Nov 26, 2026 00:00:00 UTC (Thursday) -> +60 days = Jan 25, 2027 (Monday) -> 42 Mon-Fri workdays
        let anchorDate = DateComponents(calendar: utcCal, timeZone: utcCal.timeZone, year: 2026, month: 11, day: 26).date!
        let deadline60d = utcCal.date(byAdding: .day, value: 60, to: anchorDate)!

        var savedPlan = ProjectPublishPlan.defaultPlan(for: p27Project.id)
        savedPlan.plannedPublishDate = deadline60d
        savedPlan.plannedOffDays = 0
        savedPlan.trimPresetId = "graphic_novel_6x9"
        savedPlan.trimWidthMm = 152.4
        savedPlan.trimHeightMm = 228.6
        savedPlan.bleedMm = 3.175
        savedPlan.paperStockPresetId = "ingram_color_70"
        savedPlan.paperCaliperMmPerPage = 0.0596
        savedPlan.coverThicknessMm = 0.25
        savedPlan.isbn13 = "978-0-306-40615-7"
        savedPlan.edition = "First Printing"
        try repo.upsertProjectPublishPlan(savedPlan)

        let fetchedPlan = try repo.fetchProjectPublishPlan(projectId: p27Project.id)
        guard fetchedPlan.isbn13 == "978-0-306-40615-7",
              fetchedPlan.edition == "First Printing",
              abs((fetchedPlan.plannedPublishAt ?? 0) - deadline60d.timeIntervalSince1970) < 1.0 else {
            throw VerificationError.failed("ProjectPublishPlan SQLite upsert/fetch mismatch")
        }

        let p27Assets = try repo.fetchAssets(projectId: p27Project.id)
        let p27AssetsById = Dictionary(uniqueKeysWithValues: p27Assets.map { ($0.id, $0) })
        let p27PreFlight0 = PublishExportEngine.buildPreFlightReport(
            chapters: try repo.fetchChapters(projectId: p27Project.id),
            beats: try repo.fetchBeats(projectId: p27Project.id),
            placements: try repo.fetchPlacements(projectId: p27Project.id),
            assetsById: p27AssetsById
        )
        let p27QuotaReport0 = StoryQuotaReport(
            storyWideItems: [],
            chapterGroups: [],
            allItems: [],
            placedPageCount: 100,
            totalQuotas: 0,
            metQuotas: 0,
            missingQuotas: 0,
            totalRequiredHits: 0,
            totalFulfilledCappedHits: 0,
            totalMissingHits: 0
        )

        // 0% contingency against Date Chain: publishDate (Jan 25) - 5 cal days = uploadDate (Jan 20) - 1 cal day = finishDate (Jan 19) -> 39 Mon-Fri workdays
        // 100 missing / 3.6/d (27.78d) + 200 bubbles / 20/d (10.0d) = 37.78d vs 39 workdays -> buffer +1.22d (< 5d -> .tight)
        var settingsTight = PublishPlannerSettings(
            settingsVersion: 2,
            missingArtPagesPerDay: 3.6,
            unfinishedArtPagesPerDay: 12.0,
            speechBubblesPagesPerDay: 20.0,
            uploadLeadCalendarDays: 5,
            finishBeforeUploadCalendarDays: 1,
            coverAndProofreadingDays: 0.0,
            printUploadBufferDays: 0.0,
            workingWeekdays: [2, 3, 4, 5, 6],
            contingencyPercent: 0.0,
            onTrackBufferDays: 5.0,
            defaultPrintUnit: .millimeters
        )
        let defaultPlannerSettings = PublishPlannerSettings.default
        guard defaultPlannerSettings.speechBubblesPagesPerDay == 20.0,
              defaultPlannerSettings.uploadLeadCalendarDays == 5,
              defaultPlannerSettings.finishBeforeUploadCalendarDays == 1 else {
            throw VerificationError.failed("PublishPlannerSettings default 20p/d / 5d+1d date chain mismatch")
        }

        let plannerReportTight = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsTight,
            preFlight: p27PreFlight0,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            now: anchorDate,
            calendar: utcCal
        )
        let expectedRaw = (100.0 / 3.6) + (200.0 / 20.0)
        let expectedUpload = utcCal.date(byAdding: .day, value: -5, to: deadline60d)!
        let expectedFinish = utcCal.date(byAdding: .day, value: -1, to: expectedUpload)!
        guard plannerReportTight.effectiveTargetPages == 200,
              plannerReportTight.placedPages == 100,
              plannerReportTight.readyArtPages == 100,
              plannerReportTight.missingArtPages == 100,
              plannerReportTight.unplacedReadyVaultHintCount == 15,
              plannerReportTight.remainingLetteringPages == 200,
              plannerReportTight.calendarDaysLeft == 60,
              plannerReportTight.calendarDaysUntilFinish == 54,
              plannerReportTight.workdaysUntilFinish == 39,
              plannerReportTight.availableWorkdays == 39,
              plannerReportTight.uploadDate.map({ utcCal.isDate($0, inSameDayAs: expectedUpload) }) == true,
              plannerReportTight.finishDate.map({ utcCal.isDate($0, inSameDayAs: expectedFinish) }) == true,
              abs(plannerReportTight.totalWorkdaysNeeded - expectedRaw) < 0.02,
              plannerReportTight.totalProgressPercent == 25,
              plannerReportTight.status == .tight,
              !plannerReportTight.ganttTracks.isEmpty,
              plannerReportTight.projectedFinishDate < deadline60d else {
            throw VerificationError.failed("Planner 60d/DateChain/200p forecast mismatch: status=\(plannerReportTight.status), needed=\(plannerReportTight.totalWorkdaysNeeded), avail=\(plannerReportTight.workdaysUntilFinish ?? -1), calFinish=\(plannerReportTight.calendarDaysUntilFinish ?? -1)")
        }

        // 10% contingency pushes workload to ~41.56d > 39d -> behind schedule with shift recommendation
        var settingsBehind = settingsTight
        settingsBehind.contingencyPercent = 10.0
        let plannerReportBehind = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsBehind,
            preFlight: p27PreFlight0,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            now: anchorDate,
            calendar: utcCal
        )
        guard plannerReportBehind.status == .behind,
              (plannerReportBehind.bufferWorkdays ?? 0) < 0,
              plannerReportBehind.paceAdvice.recommendedPublishDate != nil else {
            throw VerificationError.failed("Planner behind classification failed")
        }

        // Production activity log SQLite persistence + Today SOLL/IST stability
        let todayKey = PublishPlannerEngine.dayKey(for: anchorDate, calendar: utcCal)
        if let sampleAsset = p27Assets.first(where: \.isInStory) {
            try repo.logProductionActivity(
                projectId: p27Project.id,
                type: .artReady,
                delta: 2,
                dayKey: todayKey,
                assetId: sampleAsset.id,
                timestamp: anchorDate.timeIntervalSince1970
            )
        }
        try repo.logProductionActivity(
            projectId: p27Project.id,
            type: .speechBubbles,
            delta: 3,
            dayKey: todayKey,
            chapterId: p27Ch1.id,
            timestamp: anchorDate.timeIntervalSince1970
        )
        let loggedEntries = try repo.fetchProductionActivityLogs(projectId: p27Project.id, sinceDayKey: todayKey)
        guard loggedEntries.count == 2 else {
            throw VerificationError.failed("production_activity_log insert/fetch failed")
        }
        let reportWithLogs = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsTight,
            preFlight: p27PreFlight0,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            activityLogs: loggedEntries,
            now: anchorDate,
            calendar: utcCal
        )
        // missingArt = 100, artIstToday = 2, artDaysBudget = 39 - 10 = 29 -> ceil(102 / 29) = 4 SOLL, 2 IST, 2 remaining
        guard reportWithLogs.dailyWorkload.artIstToday == 2,
              reportWithLogs.dailyWorkload.bubblesIstToday == 3,
              reportWithLogs.dailyWorkload.artSollToday == 4,
              reportWithLogs.dailyWorkload.artRemainingToday == 2,
              reportWithLogs.dailyWorkload.recentSevenDays.last?.artReadyCount == 2 else {
            throw VerificationError.failed("Daily workload SOLL/IST calculation mismatch")
        }

        // Dependency + Blocker test: 3 ready artworks available for bubbles, 120 remaining lettering, 12 workdays until finish
        // bubblesSollToday = ceil(120 / 12) = 10 -> 3 doable, 7 blocked today + forced early start because art (50 missing @ 5/d = 10d) overflows 2d art window
        let depBook = try repo.createProject(name: "Dep Blocker Book", volume: "Vol. 01")
        let depCh = try repo.createChapter(projectId: depBook.id, title: "Ch 1", targetPages: 120)
        guard let depBeat = try repo.fetchBeats(projectId: depBook.id).first(where: { $0.chapterId == depCh.id }) else {
            throw VerificationError.failed("Dependency test beat missing")
        }
        for i in 0..<70 {
            let aid = UUID().uuidString
            let isReady = i < 3
            let asset = VaultAsset(
                id: aid,
                shortId: String(aid.prefix(4)).lowercased(),
                filename: "dep_\(i).png",
                filePath: plannerDummyPageURL.path,
                originalFilename: "dep_\(i).png",
                originalSha256: "d_o_\(aid)",
                currentSha256: "d_c_\(aid)",
                pixelHash: "d_p_\(aid)",
                dhash: UInt64(2000 + i),
                width: 1600,
                height: 2400,
                fileSize: 1024,
                fileExtension: "png",
                projectId: depBook.id,
                tags: isReady ? [readyTagName] : []
            )
            try repo.insertAsset(asset)
            try repo.addPlacement(beatId: depBeat.id, assetId: aid)
        }
        // Finish Date = Dec 11, 2026 (Fri): [Nov 26..Dec 11] = 12 Mon-Fri workdays; Publish = Dec 11 + 6 cal days = Dec 17
        var depPlan = ProjectPublishPlan.defaultPlan(for: depBook.id)
        depPlan.plannedPublishDate = DateComponents(calendar: utcCal, timeZone: utcCal.timeZone, year: 2026, month: 12, day: 17).date!
        var depSettings = defaultPlannerSettings
        depSettings.missingArtPagesPerDay = 5.0
        depSettings.unfinishedArtPagesPerDay = 12.0
        depSettings.speechBubblesPagesPerDay = 20.0
        let depAssets = try repo.fetchAssets(projectId: depBook.id)
        let depPreFlight = PublishExportEngine.buildPreFlightReport(
            chapters: try repo.fetchChapters(projectId: depBook.id),
            beats: try repo.fetchBeats(projectId: depBook.id),
            placements: try repo.fetchPlacements(projectId: depBook.id),
            assetsById: Dictionary(uniqueKeysWithValues: depAssets.map { ($0.id, $0) })
        )
        let depQuota = StoryQuotaReport(
            storyWideItems: [], chapterGroups: [], allItems: [], placedPageCount: 70,
            totalQuotas: 0, metQuotas: 0, missingQuotas: 0,
            totalRequiredHits: 0, totalFulfilledCappedHits: 0, totalMissingHits: 0
        )
        let depReport = PublishPlannerEngine.buildReport(
            plan: depPlan,
            settings: depSettings,
            preFlight: depPreFlight,
            storyQuotaReport: depQuota,
            assets: depAssets,
            now: anchorDate,
            calendar: utcCal
        )
        guard depReport.workdaysUntilFinish == 12,
              depReport.dailyWorkload.bubblesSollToday == 10,
              depReport.dailyWorkload.readyArtAvailableForBubbles == 3,
              depReport.dailyWorkload.bubblesDoableToday == 3,
              depReport.dailyWorkload.bubblesBlockedToday == 7,
              depReport.dailyWorkload.mustStartBubblesNow == true,
              depReport.dailyWorkload.isEarlyBubblesStartForced == true else {
            throw VerificationError.failed("Dependency/Blocker check failed: wd=\(depReport.workdaysUntilFinish ?? -1), soll=\(depReport.dailyWorkload.bubblesSollToday), doable=\(depReport.dailyWorkload.bubblesDoableToday), blocked=\(depReport.dailyWorkload.bubblesBlockedToday), forced=\(depReport.dailyWorkload.isEarlyBubblesStartForced)")
        }
        try repo.deleteProject(id: depBook.id)

        // Per-chapter lettering: manual count (40p), manual complete (100p), and automatic PDF completion (+100p)
        settingsTight.missingArtPagesPerDay = 5.0
        try repo.setChapterLetteringProgress(chapterId: p27Ch1.id, isComplete: false, letteredPagesOverride: 40)
        let chAfterManualCount = try repo.fetchChapters(projectId: p27Project.id)
        let preFlightManualCount = PublishExportEngine.buildPreFlightReport(
            chapters: chAfterManualCount,
            beats: try repo.fetchBeats(projectId: p27Project.id),
            placements: try repo.fetchPlacements(projectId: p27Project.id),
            assetsById: p27AssetsById
        )
        let repManualCount = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsTight,
            preFlight: preFlightManualCount,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            now: anchorDate,
            calendar: utcCal
        )
        guard repManualCount.totalLetteredPages == 40,
              repManualCount.remainingLetteringPages == 160,
              repManualCount.totalProgressPercent == 35,
              repManualCount.chapterMilestones.first?.letteringSource == .manualCount else {
            throw VerificationError.failed("Manual chapter lettered page count failed")
        }

        try repo.setChapterLetteringProgress(chapterId: p27Ch1.id, isComplete: true, letteredPagesOverride: 40)
        let p27Pdf2URL = tempRoot.appendingPathComponent("p27_act2.pdf")
        try writeTestPDF(at: p27Pdf2URL, pageCount: 100)
        try repo.setChapterPdfFile(chapterId: p27Ch2.id, filePath: p27Pdf2URL.path)

        let chAfterPdfAndComplete = try repo.fetchChapters(projectId: p27Project.id)
        let preFlightCompleteLettering = PublishExportEngine.buildPreFlightReport(
            chapters: chAfterPdfAndComplete,
            beats: try repo.fetchBeats(projectId: p27Project.id),
            placements: try repo.fetchPlacements(projectId: p27Project.id),
            assetsById: p27AssetsById
        )
        let repAllLettered = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsTight,
            preFlight: preFlightCompleteLettering,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            now: anchorDate,
            calendar: utcCal
        )
        guard repAllLettered.totalLetteredPages == 200,
              repAllLettered.remainingLetteringPages == 0,
              repAllLettered.totalProgressPercent == 75,
              repAllLettered.chapterMilestones.count == 2,
              repAllLettered.chapterMilestones[0].letteringSource == .manualComplete,
              repAllLettered.chapterMilestones[1].letteringSource == .chapterPDF,
              repAllLettered.status == .onTrack else {
            throw VerificationError.failed("Combined manual + automatic PDF lettering check failed")
        }

        // Verify lightweight titlebar PreFlight (checkAssetFilesOnDisk: false) matches full planner telemetry
        let lightweightPreFlight = PublishExportEngine.buildPreFlightReport(
            chapters: chAfterPdfAndComplete,
            beats: try repo.fetchBeats(projectId: p27Project.id),
            placements: try repo.fetchPlacements(projectId: p27Project.id),
            assetsById: p27AssetsById,
            checkAssetFilesOnDisk: false
        )
        let lightweightReport = PublishPlannerEngine.buildReport(
            plan: fetchedPlan,
            settings: settingsTight,
            preFlight: lightweightPreFlight,
            storyQuotaReport: p27QuotaReport0,
            assets: p27Assets,
            now: anchorDate,
            calendar: utcCal
        )
        guard lightweightReport.totalProgressPercent == repAllLettered.totalProgressPercent,
              lightweightReport.workdaysUntilFinish == repAllLettered.workdaysUntilFinish,
              lightweightReport.dailyWorkload.artSollToday == repAllLettered.dailyWorkload.artSollToday else {
            throw VerificationError.failed("Lightweight titlebar PreFlight/Planner parity check failed")
        }

        // Cover & Spine Spec calculation, 300 DPI PNG inspection & ISBN-13 validation
        let wrapPNG = tempRoot.appendingPathComponent("full_wrap_300dpi.png")
        try writePlainPNG(at: wrapPNG, width: 3819, height: 2775)
        let lowResPNG = tempRoot.appendingPathComponent("front_lowres.png")
        try writePlainPNG(at: lowResPNG, width: 600, height: 400)

        var specPlan = fetchedPlan
        specPlan.fullWrapCoverPath = wrapPNG.path
        specPlan.frontCoverPath = lowResPNG.path
        let specReport = PrintSpecEngine.buildReport(
            plan: specPlan,
            preFlight: preFlightCompleteLettering,
            effectiveTargetPages: 200
        )
        guard abs(specReport.spineWidthMm - 12.17) < 0.01,
              abs(specReport.fullWrapWidthMm - 323.32) < 0.02,
              specReport.fullWrapPx300.width == 3819,
              specReport.fullWrapPx300.height == 2775,
              specReport.fullWrapInspection.status == .valid,
              specReport.frontInspection.status == .failed,
              specReport.isCoverReady == true,
              case .valid = PrintSpecEngine.validateISBN13("978-0-306-40615-7"),
              case .invalid = PrintSpecEngine.validateISBN13("978-0-306-40615-0") else {
            throw VerificationError.failed("PrintSpecEngine spine/wrap/DPI/ISBN verification failed")
        }

        // PublishExportRecord insert, descending fetch, delete & project delete cascade
        let expRec1 = PublishExportRecord(
            projectId: p27Project.id,
            outputPath: tempRoot.appendingPathComponent("book_v1.pdf").path,
            filename: "book_v1.pdf",
            mergedChapterCount: 2,
            totalPageCount: 200,
            fileSize: 4096,
            iccProfileName: "Preserve Chapter PDFs",
            engineUsed: "PyPDF2",
            exportedAt: 1000.0
        )
        let expRec2 = PublishExportRecord(
            projectId: p27Project.id,
            outputPath: tempRoot.appendingPathComponent("book_v2.pdf").path,
            filename: "book_v2.pdf",
            mergedChapterCount: 2,
            totalPageCount: 200,
            fileSize: 8192,
            iccProfileName: "FOGRA39",
            engineUsed: "Ghostscript",
            exportedAt: 2000.0
        )
        try repo.insertPublishExportRecord(expRec1)
        try repo.insertPublishExportRecord(expRec2)
        let historyDesc = try repo.fetchPublishExportHistory(projectId: p27Project.id)
        guard historyDesc.count == 2,
              historyDesc[0].id == expRec2.id,
              historyDesc[1].id == expRec1.id else {
            throw VerificationError.failed("PublishExportRecord ordering failed")
        }
        try repo.deletePublishExportRecord(id: expRec1.id)
        let historyAfterDel = try repo.fetchPublishExportHistory(projectId: p27Project.id)
        guard historyAfterDel.count == 1 && historyAfterDel[0].id == expRec2.id else {
            throw VerificationError.failed("PublishExportRecord delete failed")
        }
        try repo.deleteProject(id: p27Project.id)
        let historyAfterCascade = try repo.fetchPublishExportHistory(projectId: p27Project.id)
        let activityAfterCascade = try repo.fetchProductionActivityLogs(projectId: p27Project.id, sinceDayKey: nil)
        guard historyAfterCascade.isEmpty && activityAfterCascade.isEmpty else {
            throw VerificationError.failed("PublishExportRecord / production_activity_log cascade delete failed")
        }

        print("[PASS] 27. Publication Planner, Chapter Lettering Tracking, Cover/Spine Print Specs & Export History")

        // 28. Batch Import Engine: Subfolder Toggle, Parallel Triage Analysis, In-Batch Dedup & Cancel
        let batchRoot = tempRoot.appendingPathComponent("BatchImportRoot", isDirectory: true)
        let subA = batchRoot.appendingPathComponent("subA", isDirectory: true)
        let subANested = subA.appendingPathComponent("nested", isDirectory: true)
        let subB = batchRoot.appendingPathComponent("subB", isDirectory: true)
        let hiddenDir = batchRoot.appendingPathComponent(".hidden", isDirectory: true)
        try FileManager.default.createDirectory(at: subANested, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: subB, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: hiddenDir, withIntermediateDirectories: true)

        let topImg = batchRoot.appendingPathComponent("top1.png")
        let subAImg = subA.appendingPathComponent("a1.png")
        let nestedImg = subANested.appendingPathComponent("n1.png")
        let dupOfA1Img = subB.appendingPathComponent("z_dup_of_a1.png")
        let hiddenImg = hiddenDir.appendingPathComponent("skip_hidden.png")

        try createTestPNG(at: topImg, keyword: "prompt", value: "lilith standing in castle")
        try writePlainPNG(at: subAImg, width: 72, height: 96)
        try writePlainPNG(at: nestedImg, width: 96, height: 72)
        try FileManager.default.copyItem(at: subAImg, to: dupOfA1Img) // Exact copy across subfolders
        try writePlainPNG(at: hiddenImg, width: 48, height: 48)

        let recursiveDiscovery = BatchImportEngine.collectImageURLs(
            from: [batchRoot],
            excludingPaths: [],
            includeSubfolders: true
        )
        let topOnlyDiscovery = BatchImportEngine.collectImageURLs(
            from: [batchRoot],
            excludingPaths: [],
            includeSubfolders: false
        )
        guard recursiveDiscovery.urls.count == 4,
              recursiveDiscovery.folderCount == 4,
              !recursiveDiscovery.urls.contains(where: { $0.lastPathComponent == "skip_hidden.png" }),
              topOnlyDiscovery.urls.count == 1,
              topOnlyDiscovery.folderCount == 1,
              topOnlyDiscovery.urls[0].lastPathComponent == "top1.png" else {
            throw VerificationError.failed("Folder discovery subfolder toggle verification failed (rec=\(recursiveDiscovery.urls.count)/\(recursiveDiscovery.folderCount), top=\(topOnlyDiscovery.urls.count))")
        }

        // Put `top1.png` copy into Vault index to test in-memory 3-layer duplicate matching alongside in-batch dedup
        let topSha = try ImageIntegrityEngine.computeFileSHA256(url: topImg)
        let topFP = ImageIntegrityEngine.computePixelFingerprint(url: topImg)
        let p28Project = try repo.createProject(name: "Batch Verify", volume: "Vol. 01")
        let p28Char = try repo.createCharacter(projectId: p28Project.id, name: "Lilith", species: "Demon")
        let indexedVaultAsset = VaultAsset(
            id: UUID().uuidString,
            shortId: "v28a",
            filename: "vault_top1.png",
            filePath: topImg.path,
            originalFilename: "top1.png",
            originalSha256: topSha,
            currentSha256: topSha,
            pixelHash: topFP.pixelHash,
            dhash: topFP.dhash,
            width: topFP.width,
            height: topFP.height,
            fileSize: topFP.fileSize,
            fileExtension: "png",
            characterId: p28Char.id,
            projectId: p28Project.id
        )
        let p28VaultIndex = VaultAssetHashIndex(assets: [indexedVaultAsset])

        final class P28ProgressRecorder: @unchecked Sendable {
            private let lock = NSLock()
            var maxProcessed = 0
            func record(_ val: Int) {
                lock.lock()
                if val > maxProcessed { maxProcessed = val }
                lock.unlock()
            }
        }
        let progressRecorder = P28ProgressRecorder()

        let batchRes = await BatchImportEngine.analyzeTriageBatch(
            urls: recursiveDiscovery.urls,
            vaultIndex: p28VaultIndex,
            presetCharacterId: nil,
            presetTags: [],
            availableTags: tags,
            characters: [p28Char],
            tagCategoryMap: [:],
            cancelFlag: AtomicCancelFlag(),
            maxConcurrency: 4
        ) { update in
            progressRecorder.record(update.processed)
        }

        guard batchRes.processedCount == 4,
              batchRes.inBatchSkippedCount == 1,
              batchRes.items.count == 3,
              batchRes.items.contains(where: { $0.filename == "a1.png" }),
              !batchRes.items.contains(where: { $0.filename == "z_dup_of_a1.png" }),
              batchRes.vaultDuplicateCount == 1,
              batchRes.items.first(where: { $0.filename == "top1.png" })?.duplicateOfAsset?.id == indexedVaultAsset.id,
              progressRecorder.maxProcessed == 4,
              batchRes.wasCancelled == false else {
            throw VerificationError.failed("Parallel BatchImportEngine dedup/index check failed: items=\(batchRes.items.count), skipped=\(batchRes.inBatchSkippedCount), dups=\(batchRes.vaultDuplicateCount)")
        }

        // Pre-cancelled flag should abort cleanly with zero items and wasCancelled == true
        let cancelledRes = await BatchImportEngine.analyzeTriageBatch(
            urls: recursiveDiscovery.urls,
            vaultIndex: p28VaultIndex,
            presetCharacterId: nil,
            presetTags: [],
            availableTags: tags,
            characters: [p28Char],
            tagCategoryMap: [:],
            cancelFlag: AtomicCancelFlag(initiallyCancelled: true),
            maxConcurrency: 4
        )
        guard cancelledRes.wasCancelled, cancelledRes.items.isEmpty else {
            throw VerificationError.failed("BatchImportEngine cancel flag check failed")
        }

        try repo.deleteProject(id: p28Project.id)
        print("[PASS] 28. Batch Import Engine: Subfolder Toggle, Parallel Analysis, In-Batch Dedup & Cancel")

        // 29. Architecture Hardening: SQLite Savepoints & Step Errors, OmniFormatters & CGImage ThumbnailCache
        let db29Path = tempRoot.appendingPathComponent("hardening29.sqlite").path
        let db29 = try SQLiteDatabase(path: db29Path)
        let busyTimeouts: [Int] = try db29.query(sql: "PRAGMA busy_timeout;") { stmt in
            SQLiteDatabase.columnInt(stmt, index: 0)
        }
        guard (busyTimeouts.first ?? 0) >= 5000 else {
            throw VerificationError.failed("Expected busy_timeout >= 5000, got \(busyTimeouts)")
        }

        try db29.execute(sql: "CREATE TABLE kv29 (id INTEGER PRIMARY KEY, val TEXT NOT NULL);")
        try db29.transaction {
            try db29.executeUpdate(sql: "INSERT INTO kv29 (id, val) VALUES (?, ?);", bindings: [1, "outer"])
            do {
                try db29.transaction {
                    try db29.executeUpdate(sql: "INSERT INTO kv29 (id, val) VALUES (?, ?);", bindings: [2, "inner_abort"])
                    throw VerificationError.failed("intentional inner rollback")
                }
                throw VerificationError.failed("Inner failing transaction should have thrown")
            } catch VerificationError.failed("intentional inner rollback") {
                // Expected savepoint rollback
            }
            try db29.transaction {
                try db29.executeUpdate(sql: "INSERT INTO kv29 (id, val) VALUES (?, ?);", bindings: [3, "inner_commit"])
            }
        }
        let committedIds: [Int] = try db29.query(sql: "SELECT id FROM kv29 ORDER BY id ASC;") { stmt in
            SQLiteDatabase.columnInt(stmt, index: 0)
        }
        guard committedIds == [1, 3] else {
            throw VerificationError.failed("Savepoint nesting failed: expected [1, 3], got \(committedIds)")
        }

        var queryStepThrew = false
        do {
            let _: [Int] = try db29.query(sql: "INSERT INTO kv29 (id, val) VALUES (1, 'dup') RETURNING id;") { stmt in
                SQLiteDatabase.columnInt(stmt, index: 0)
            }
        } catch {
            queryStepThrew = true
        }
        guard queryStepThrew else {
            throw VerificationError.failed("SQLiteDatabase.query should throw on sqlite3_step error")
        }

        let sampleDate29 = Date(timeIntervalSince1970: 1_700_000_000)
        let shortMonth29 = OmniFormatters.shortMonthDay(sampleDate29)
        let medium29 = OmniFormatters.mediumDate(sampleDate29)
        let weekday29 = OmniFormatters.weekdayShortDate(sampleDate29)
        let backupTs29 = OmniFormatters.backupTimestamp(sampleDate29)
        guard shortMonth29.contains("Nov"),
              medium29.contains("2023"),
              !weekday29.isEmpty,
              !backupTs29.isEmpty,
              OmniFormatters.fileBytes(0) == "0 KB",
              !OmniFormatters.fileBytes(2048).isEmpty else {
            throw VerificationError.failed("OmniFormatters check failed: \(shortMonth29) / \(medium29)")
        }

        let thumbDir29 = tempRoot.appendingPathComponent("thumb29", isDirectory: true)
        let thumbCache29 = ThumbnailCache(cacheDirectory: thumbDir29)
        let png29URL = tempRoot.appendingPathComponent("thumb29_src.png")
        try writePlainPNG(at: png29URL, width: 320, height: 180)
        guard let thumbImg29 = await thumbCache29.thumbnail(forKey: "k29", fileURL: png29URL, maxPixelSize: 160),
              thumbImg29.size.width > 0, thumbImg29.size.width <= 160 else {
            throw VerificationError.failed("ThumbnailCache thumbnail decode/resize failed")
        }
        guard thumbCache29.computeDiskStats().thumbnailCount == 1 else {
            throw VerificationError.failed("ThumbnailCache expected 1 cached thumbnail on disk")
        }
        guard FileManager.default.fileExists(atPath: thumbCache29.cacheFileURL(forKey: "k29").path) else {
            throw VerificationError.failed("ThumbnailCache JPEG file missing on disk")
        }
        guard thumbCache29.cachedImage(forKey: "k29", fileURL: png29URL) != nil else {
            throw VerificationError.failed("ThumbnailCache cachedImage lookup failed")
        }
        guard let fullImg29 = await thumbCache29.fullImage(fileURL: png29URL, maxPixelSize: 200),
              fullImg29.size.width > 0 else {
            throw VerificationError.failed("ThumbnailCache fullImage decode failed")
        }
        thumbCache29.invalidate(key: "k29")
        guard thumbCache29.computeDiskStats().thumbnailCount == 0,
              !FileManager.default.fileExists(atPath: thumbCache29.cacheFileURL(forKey: "k29").path) else {
            throw VerificationError.failed("ThumbnailCache invalidate did not clear disk cache")
        }
        print("[PASS] 29. Hardening: SQLite busy_timeout & Savepoints, query() Step Errors, OmniFormatters & CGImage ThumbnailCache")

        // 30. Pages Status Ledger: Per-Page Speech Bubbles Migration, Roll-Up & Placement Preservation
        let schemaDb30 = try SQLiteDatabase(path: dbURL.path)
        let placementCols30: [String] = try schemaDb30.query(sql: "PRAGMA table_info(story_placements);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1).lowercased()
        }
        guard placementCols30.contains("is_speech_bubble_done") else {
            throw VerificationError.failed("story_placements missing is_speech_bubble_done column")
        }

        // Legacy schema migration check (pre-is_speech_bubble_done story_placements table)
        let legacyDbPath30 = tempRoot.appendingPathComponent("legacy_p30.sqlite").path
        let legacyDb30 = try SQLiteDatabase(path: legacyDbPath30)
        try legacyDb30.execute(sql: """
            CREATE TABLE story_placements (
                id TEXT PRIMARY KEY,
                beat_id TEXT NOT NULL,
                asset_id TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                created_at REAL NOT NULL
            );
        """)
        _ = try VaultRepository(databasePath: legacyDbPath30)
        let migratedCols30: [String] = try legacyDb30.query(sql: "PRAGMA table_info(story_placements);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1).lowercased()
        }
        guard migratedCols30.contains("is_speech_bubble_done") else {
            throw VerificationError.failed("Legacy story_placements migration did not add is_speech_bubble_done")
        }

        let p30Project = try repo.createProject(name: "Pages Ledger Book", volume: "Vol. 01")
        let p30Ch = try repo.createChapter(projectId: p30Project.id, title: "Ledger Ch 1", targetPages: 3)
        let p30Beats = try repo.fetchBeats(projectId: p30Project.id)
        guard let p30Beat1 = p30Beats.first(where: { $0.chapterId == p30Ch.id }) else {
            throw VerificationError.failed("Check 30 initial beat missing")
        }
        let p30Beat2 = try repo.createBeat(chapterId: p30Ch.id, title: "Beat 2", targetPages: 0)

        var p30PlacedAssets: [VaultAsset] = []
        var p30PlacementIds: [String] = []
        for idx in 0..<3 {
            let aid = UUID().uuidString
            let isArtReady = idx < 2
            let asset = VaultAsset(
                id: aid,
                shortId: String(aid.prefix(4)).lowercased(),
                filename: "p30_\(idx).png",
                filePath: plannerDummyPageURL.path,
                originalFilename: "p30_\(idx).png",
                originalSha256: "p30_orig_\(aid)",
                currentSha256: "p30_curr_\(aid)",
                pixelHash: "p30_pix_\(aid)",
                dhash: UInt64(idx + 3000),
                width: 1600,
                height: 2400,
                fileSize: 1024,
                fileExtension: "png",
                projectId: p30Project.id,
                tags: isArtReady ? [WorkflowStage.ready.tag] : []
            )
            try repo.insertAsset(asset)
            let pl = try repo.addPlacement(beatId: p30Beat1.id, assetId: aid)
            p30PlacedAssets.append(asset)
            p30PlacementIds.append(pl.id)
        }

        try repo.setPlacementSpeechBubbleDone(placementId: p30PlacementIds[0], done: true)
        try repo.setPlacementSpeechBubbleDone(placementId: p30PlacementIds[1], done: true)

        let p30FetchedPlacements = try repo.fetchPlacements(projectId: p30Project.id)
        guard p30FetchedPlacements.map(\.isSpeechBubbleDone) == [true, true, false] else {
            throw VerificationError.failed("Expected [true, true, false] speech bubble states, got \(p30FetchedPlacements.map(\.isSpeechBubbleDone))")
        }

        let p30AssetsFetched = try repo.fetchAssets(projectId: p30Project.id)
        let p30AssetsById = Dictionary(uniqueKeysWithValues: p30AssetsFetched.map { ($0.id, $0) })
        let p30ChaptersFetched = try repo.fetchChapters(projectId: p30Project.id)
        let p30BeatsFetched = try repo.fetchBeats(projectId: p30Project.id)

        let p30PreFlight = PublishExportEngine.buildPreFlightReport(
            chapters: p30ChaptersFetched,
            beats: p30BeatsFetched,
            placements: p30FetchedPlacements,
            assetsById: p30AssetsById
        )
        guard p30PreFlight.speechBubblesDoneCount == 2,
              p30PreFlight.fullyCompleteCount == 2,
              p30PreFlight.chapterSummaries.first?.speechBubblesDoneCount == 2 else {
            throw VerificationError.failed("PreFlightReport per-page speech bubbles mismatch: total=\(p30PreFlight.speechBubblesDoneCount), complete=\(p30PreFlight.fullyCompleteCount)")
        }

        var p30Plan = ProjectPublishPlan.defaultPlan(for: p30Project.id)
        p30Plan.plannedPublishDate = deadline60d
        try repo.logProductionActivity(
            projectId: p30Project.id,
            type: .speechBubbles,
            delta: 2,
            dayKey: PublishPlannerEngine.dayKey(for: anchorDate),
            chapterId: p30Ch.id
        )
        let p30Logs = try repo.fetchProductionActivityLogs(
            projectId: p30Project.id,
            sinceDayKey: PublishPlannerEngine.dayKey(for: anchorDate)
        )
        let p30QuotaEmpty = StoryQuotaReport(
            storyWideItems: [], chapterGroups: [], allItems: [], placedPageCount: 3,
            totalQuotas: 0, metQuotas: 0, missingQuotas: 0,
            totalRequiredHits: 0, totalFulfilledCappedHits: 0, totalMissingHits: 0
        )
        let p30Report = PublishPlannerEngine.buildReport(
            plan: p30Plan,
            settings: defaultPlannerSettings,
            preFlight: p30PreFlight,
            storyQuotaReport: p30QuotaEmpty,
            assets: p30AssetsFetched,
            activityLogs: p30Logs,
            now: anchorDate,
            calendar: utcCal
        )
        guard p30Report.totalLetteredPages == 2,
              p30Report.remainingLetteringPages == 1,
              p30Report.chapterMilestones.first?.letteringSource == .perPage,
              abs(p30Report.totalProgressRatio - (2.0 / 3.0)) < 0.0001,
              p30Report.dailyWorkload.bubblesIstToday == 2 else {
            throw VerificationError.failed("PublishPlanner per-page roll-up mismatch: lettered=\(p30Report.totalLetteredPages), source=\(String(describing: p30Report.chapterMilestones.first?.letteringSource)), ratio=\(p30Report.totalProgressRatio), today=\(p30Report.dailyWorkload.bubblesIstToday)")
        }

        // Bulk chapter toggle sets all placed pages Done ✓
        try repo.setChapterPlacementsSpeechBubbleDone(chapterId: p30Ch.id, done: true)
        let p30PlacementsAll = try repo.fetchPlacements(projectId: p30Project.id)
        let p30PreFlightAll = PublishExportEngine.buildPreFlightReport(
            chapters: p30ChaptersFetched,
            beats: p30BeatsFetched,
            placements: p30PlacementsAll,
            assetsById: p30AssetsById
        )
        let p30ReportAll = PublishPlannerEngine.buildReport(
            plan: p30Plan,
            settings: defaultPlannerSettings,
            preFlight: p30PreFlightAll,
            storyQuotaReport: p30QuotaEmpty,
            assets: p30AssetsFetched,
            activityLogs: p30Logs,
            now: anchorDate,
            calendar: utcCal
        )
        guard p30PreFlightAll.speechBubblesDoneCount == 3,
              p30ReportAll.totalLetteredPages == 3,
              p30ReportAll.remainingLetteringPages == 0 else {
            throw VerificationError.failed("Bulk chapter setChapterPlacementsSpeechBubbleDone failed")
        }

        // Moving placement across beats preserves is_speech_bubble_done
        try repo.movePlacementsForAsset(assetId: p30PlacedAssets[0].id, projectId: p30Project.id, toBeatId: p30Beat2.id)
        let p30PlacementsAfterMove = try repo.fetchPlacements(projectId: p30Project.id)
        guard let movedP30 = p30PlacementsAfterMove.first(where: { $0.assetId == p30PlacedAssets[0].id }),
              movedP30.beatId == p30Beat2.id,
              movedP30.isSpeechBubbleDone == true else {
            throw VerificationError.failed("movePlacementsForAsset did not preserve is_speech_bubble_done")
        }

        try repo.deleteProject(id: p30Project.id)
        print("[PASS] 30. Pages Status Ledger: Per-Page Speech Bubbles, Planner Roll-Up & Placement Preservation")

        // Check 31: Workspace 2 Phase 1 (AI-Manga Production Manager)
        let w2Project = try repo.createProject(name: "Verify W2 Production", volume: "Vol 1", status: "Active")
        let expectedW2Tables = [
            "w2_project_config", "w2_character_profiles", "w2_sections",
            "w2_chapters", "w2_pages", "w2_page_candidates",
            "w2_qc_issues", "w2_checklists", "w2_exports"
        ]
        let existingTables = try repo.db.query(
            sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE 'w2_%';"
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        let existingTableSet = Set(existingTables)
        for tableName in expectedW2Tables {
            guard existingTableSet.contains(tableName) else {
                throw VerificationError.failed("Workspace 2 missing expected table: \(tableName)")
            }
        }

        // Verify Config + T-14 + Deadline History
        var w2Config = try repo.fetchW2ProjectConfig(projectId: w2Project.id)
        w2Config.targetDeadline = "2026-06-30"
        w2Config.deadlineHistory.append(W2DeadlineHistoryEntry(
            previousDeadline: nil,
            newDeadline: "2026-06-30",
            reason: "Initial verification deadline"
        ))
        try repo.upsertW2ProjectConfig(w2Config)
        let loadedW2Config = try repo.fetchW2ProjectConfig(projectId: w2Project.id)
        guard loadedW2Config.tMinus14Date == "2026-06-16",
              loadedW2Config.deadlineHistory.count == 1 else {
            throw VerificationError.failed("Workspace 2 T-14 computation or deadline history failed")
        }

        // Verify Character Profile + Prompt Baseline
        let w2Char = try repo.createCharacter(projectId: w2Project.id, name: "Ren Kurosawa", species: "Human", role: "Lead")
        let w2Profile = W2CharacterProfile(
            characterId: w2Char.id,
            projectId: w2Project.id,
            visualIdentitySummary: "messy dark hair, scarred brow, worn trenchcoat",
            promptBaseline: "Ren Kurosawa, lean swordsman, messy black hair, vertical scar over left eyebrow, worn dark coat",
            promptConstraints: "keep left brow scar consistent, no color",
            approvedReferenceAssetIds: [],
            signatureProps: "wrapped katana"
        )
        try repo.upsertW2CharacterProfile(w2Profile)
        let fetchedProfiles = try repo.fetchW2CharacterProfiles(projectId: w2Project.id)
        guard fetchedProfiles.first?.promptBaseline == w2Profile.promptBaseline else {
            throw VerificationError.failed("Workspace 2 character profile roundtrip failed")
        }

        // Verify Section, 12p Spread Scaffold, and 17p Over-Max Advisory
        let w2Section = try repo.createW2Section(projectId: w2Project.id, title: "Act I", subtitle: "Opening")
        let scaffolded12 = try repo.createW2Chapter(
            projectId: w2Project.id,
            sectionId: w2Section.id,
            title: "Rain at Station 9",
            targetPageCount: 12,
            scaffold: .standard12Pages
        )
        guard scaffolded12.pages.count == 12,
              scaffolded12.pages.first?.spreadNumber == 1,
              scaffolded12.pages.last?.spreadNumber == 6 else {
            throw VerificationError.failed("Workspace 2 12-page spread scaffold did not generate 12 pages across 6 spreads")
        }

        var page1 = scaffolded12.pages[0]
        page1.primaryCharacterId = w2Char.id
        page1.sceneDescription = "Standing beneath flickering station lamp in rain"
        page1.poseAction = "coat collar raised, hand resting on hilt"
        page1.expression = "calm vigilance"
        page1.cameraShot = "low-angle medium shot"
        page1.specialInstructions = "strong rim highlight on raindrops"
        try repo.updateW2Page(page1)

        let builtPrompt = Workspace2PromptBuilder.build(
            page: page1,
            projectConfig: loadedW2Config,
            primaryCharacterProfile: w2Profile,
            primaryCharacter: w2Char
        )
        for requiredBlock in [
            "[CHARACTER BASE]", "[POSE]", "[EXPRESSION]", "[SCENE]",
            "[CAMERA AND COMPOSITION]", "[STYLE]", "[CONSTRAINTS]", "[SPECIAL INSTRUCTIONS]"
        ] {
            guard builtPrompt.finalText.contains(requiredBlock) else {
                throw VerificationError.failed("7-block prompt missing block: \(requiredBlock)")
            }
        }

        // Verify Non-Destructive v1/v2/v3 Versioning + Selection + Rejection
        let candDir = tempRoot.appendingPathComponent("w2_cands", isDirectory: true)
        try FileManager.default.createDirectory(at: candDir, withIntermediateDirectories: true)
        var createdCandidates: [W2PageCandidate] = []
        for idx in 1...3 {
            let fURL = candDir.appendingPathComponent("p1_v\(idx).png")
            try writePlainPNG(at: fURL, width: 64 + idx, height: 96)
            let cand = try repo.addW2Candidate(
                projectId: w2Project.id,
                pageId: page1.id,
                filePath: fURL.path,
                originalFilename: fURL.lastPathComponent,
                width: 64 + idx,
                height: 96,
                promptUsed: builtPrompt.finalText
            )
            createdCandidates.append(cand)
        }
        try repo.selectW2Candidate(pageId: page1.id, candidateId: createdCandidates[1].id)
        try repo.setW2CandidateRejection(candidateId: createdCandidates[0].id, isRejected: true, rejectionNote: "Extra finger artifact")

        let fetchedCandidates = try repo.fetchW2Candidates(projectId: w2Project.id).filter { $0.pageId == page1.id }
        let vSelected = fetchedCandidates.first(where: { $0.id == createdCandidates[1].id })
        let vRejected = fetchedCandidates.first(where: { $0.id == createdCandidates[0].id })
        guard fetchedCandidates.count == 3,
              Set(fetchedCandidates.map(\.versionNumber)) == [1, 2, 3],
              vSelected?.isSelected == true,
              vRejected?.isRejected == true,
              vRejected?.rejectionNote == "Extra finger artifact" else {
            throw VerificationError.failed("Workspace 2 candidate versioning/selection/rejection failed")
        }

        // Verify Reorder Renumbers Page & Spread Numbers Cleanly
        var reorderedIds = scaffolded12.pages.map(\.id)
        reorderedIds.swapAt(0, 2)
        try repo.reorderW2Pages(chapterId: scaffolded12.chapter.id, orderedPageIds: reorderedIds)
        let afterReorder = try repo.fetchW2Pages(projectId: w2Project.id)
            .filter { $0.chapterId == scaffolded12.chapter.id }
            .sorted { $0.pageNumber < $1.pageNumber }
        guard afterReorder[0].id == reorderedIds[0],
              afterReorder[0].pageNumber == 1,
              afterReorder[0].spreadNumber == 1,
              afterReorder[2].id == reorderedIds[2],
              afterReorder[2].pageNumber == 3,
              afterReorder[2].spreadNumber == 2 else {
            throw VerificationError.failed("Workspace 2 reorderW2Pages failed to renumber page/spread numbers")
        }

        // Verify Over-16p Guardrail Diagnostic Severity
        let overMaxAssessment = Workspace2DiagnosticsEngine.assessChapterLength(
            actualPageCount: 17,
            targetPageCount: 17,
            config: loadedW2Config
        )
        guard overMaxAssessment.severity == .overMax else {
            throw VerificationError.failed("Expected 17-page chapter to trigger .overMax assessment")
        }

        try repo.deleteProject(id: w2Project.id)
        print("[PASS] 31. Workspace 2 Phase 1: Isolated w2_* Tables, Spread Scaffold, 7-Block Prompt, Non-Destructive Candidates & Diagnostics")

        // Check 32: Workspace 3 Option A (Blueprint Enhancements Over Real Story Chapters, Beats, Placements & Characters)
        let w3Project = try repo.createProject(name: "Verify W3 Option A", volume: "Vol 1", status: "Active")
        let expectedW3Tables = ["w3_chapter_guardrails", "w3_beat_specs", "w3_beat_candidates"]
        let w3TablesFound = try repo.db.query(
            sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE 'w3_%';"
        ) { SQLiteDatabase.columnString($0, index: 0) }
        let w3TableSet = Set(w3TablesFound)
        for tableName in expectedW3Tables {
            guard w3TableSet.contains(tableName) else {
                throw VerificationError.failed("Workspace 3 missing expected table: \(tableName)")
            }
        }

        let w3Char = try repo.createCharacter(projectId: w3Project.id, name: "Mina Sato", species: "Human", role: "Lead")
        let w3CharProfile = W2CharacterProfile(
            characterId: w3Char.id,
            projectId: w3Project.id,
            visualIdentitySummary: "bob-cut silver hair, dark coat",
            promptBaseline: "Mina Sato, sharp eyes, silver bob hair, belted dark coat",
            promptConstraints: "consistent silver hair shine, no color accents",
            approvedReferenceAssetIds: [],
            signatureProps: "brass pocket compass"
        )
        try repo.upsertW2CharacterProfile(w3CharProfile)
        var w3Config = try repo.fetchW2ProjectConfig(projectId: w3Project.id)
        w3Config.targetDeadline = "2026-07-15"
        try repo.upsertW2ProjectConfig(w3Config)

        let w3Chapter = try repo.createChapter(projectId: w3Project.id, title: "Station Prologue", targetPages: 17)
        let w3Guardrail = W3ChapterGuardrail(
            chapterId: w3Chapter.id,
            projectId: w3Project.id,
            standardMaxPages: 12,
            hardWarnMaxPages: 16,
            overLimitJustification: "Two-part confrontation requires 17 pages."
        )
        try repo.upsertW3ChapterGuardrail(w3Guardrail)
        let fetchedGuardrails = try repo.fetchW3ChapterGuardrails(projectId: w3Project.id)
        let w3Assessment = Workspace3GuardrailsEngine.assessChapter(
            chapter: w3Chapter,
            placedCount: 17,
            guardrail: fetchedGuardrails.first,
            config: w3Config
        )
        guard w3Assessment.severity == .overMax,
              w3Assessment.missingJustification == false else {
            throw VerificationError.failed("Workspace 3 chapter guardrail assessment failed for 17p chapter with justification")
        }

        let w3Beat = try repo.createBeat(chapterId: w3Chapter.id, title: "Platform Arrival", description: "Rainy midnight platform", targetPages: 4)
        let w3Spec = W3BeatSpec(
            beatId: w3Beat.id,
            projectId: w3Project.id,
            primaryCharacterId: w3Char.id,
            sceneDescription: "Mina steps off the empty train onto slick wet concrete",
            poseAction: "gripping coat lapel, raising brass compass",
            expression: "cool determination",
            cameraShot: "wide tracking medium shot",
            backgroundPreference: .minimal,
            transitionCut: .sceneToScene,
            changeFromPrevious: "New station location established",
            specialInstructions: "crisp ink contrast on rain"
        )
        try repo.upsertW3BeatSpec(w3Spec)
        let fetchedSpecs = try repo.fetchW3BeatSpecs(projectId: w3Project.id)
        guard let savedSpec = fetchedSpecs.first(where: { $0.beatId == w3Beat.id }) else {
            throw VerificationError.failed("Workspace 3 beat spec roundtrip failed")
        }
        let adaptedW3Prompt = Workspace2PromptBuilder.build(
            page: savedSpec.toW2PageAdapter(for: w3Beat, chapterPageIndex: 0),
            projectConfig: w3Config,
            primaryCharacterProfile: w3CharProfile,
            primaryCharacter: w3Char
        )
        for block in ["[CHARACTER BASE]", "[POSE]", "[EXPRESSION]", "[SCENE]", "[CAMERA AND COMPOSITION]", "[STYLE]", "[CONSTRAINTS]", "[SPECIAL INSTRUCTIONS]"] {
            guard adaptedW3Prompt.finalText.contains(block) else {
                throw VerificationError.failed("Workspace 3 beat prompt missing block \(block)")
            }
        }

        let w3CandDir = tempRoot.appendingPathComponent("w3_cands", isDirectory: true)
        try FileManager.default.createDirectory(at: w3CandDir, withIntermediateDirectories: true)
        var w3Assets: [VaultAsset] = []
        var w3Candidates: [W3BeatCandidate] = []
        for idx in 1...3 {
            let pngURL = w3CandDir.appendingPathComponent("beat_v\(idx).png")
            try writePlainPNG(at: pngURL, width: 70 + idx, height: 100)
            let aid = UUID().uuidString
            let sha = try ImageIntegrityEngine.computeFileSHA256(url: pngURL)
            let asset = VaultAsset(
                id: aid,
                shortId: String(aid.prefix(4)).lowercased(),
                filename: pngURL.lastPathComponent,
                filePath: pngURL.path,
                originalFilename: pngURL.lastPathComponent,
                originalSha256: sha,
                currentSha256: sha,
                pixelHash: "70x100:\(sha.prefix(16))",
                dhash: UInt64(idx),
                width: 70 + idx,
                height: 100,
                fileSize: 512,
                fileExtension: "png",
                characterId: w3Char.id,
                projectId: w3Project.id
            )
            try repo.insertAsset(asset)
            w3Assets.append(asset)
            let cand = try repo.addW3BeatCandidate(
                projectId: w3Project.id,
                beatId: w3Beat.id,
                assetId: asset.id,
                filePath: pngURL.path,
                originalFilename: pngURL.lastPathComponent,
                width: 70 + idx,
                height: 100,
                promptUsed: adaptedW3Prompt.finalText
            )
            w3Candidates.append(cand)
        }

        let initialPlacement = try repo.addPlacement(beatId: w3Beat.id, assetId: w3Assets[0].id, notes: "Speech bubble ready", isSpeechBubbleDone: true)
        try repo.selectW3BeatCandidate(beatId: w3Beat.id, candidateId: w3Candidates[0].id, assetId: w3Assets[0].id, placementId: initialPlacement.id)
        try repo.replacePlacementAsset(placementId: initialPlacement.id, newAssetId: w3Assets[1].id)
        try repo.selectW3BeatCandidate(beatId: w3Beat.id, candidateId: w3Candidates[1].id, assetId: w3Assets[1].id, placementId: initialPlacement.id)
        try repo.setW3BeatCandidateRejection(candidateId: w3Candidates[2].id, isRejected: true, rejectionNote: "Inconsistent coat belt")

        let afterW3Placements = try repo.fetchPlacements(projectId: w3Project.id)
        let upgradedPlacement = afterW3Placements.first(where: { $0.id == initialPlacement.id })
        let fetchedW3Cands = try repo.fetchW3BeatCandidates(projectId: w3Project.id)
        guard upgradedPlacement?.assetId == w3Assets[1].id,
              upgradedPlacement?.isSpeechBubbleDone == true,
              fetchedW3Cands.first(where: { $0.id == w3Candidates[1].id })?.isSelected == true,
              fetchedW3Cands.first(where: { $0.id == w3Candidates[2].id })?.rejectionNote == "Inconsistent coat belt" else {
            throw VerificationError.failed("Workspace 3 candidate versioning or in-place placement upgrade failed")
        }

        try repo.deleteChapter(id: w3Chapter.id)
        guard try repo.fetchW3ChapterGuardrails(projectId: w3Project.id).isEmpty,
              try repo.fetchW3BeatSpecs(projectId: w3Project.id).isEmpty,
              try repo.fetchW3BeatCandidates(projectId: w3Project.id).isEmpty else {
            throw VerificationError.failed("Deleting StoryChapter did not cascade-delete w3_* child records")
        }

        try repo.deleteProject(id: w3Project.id)
        print("[PASS] 32. Workspace 3 Option A: Blueprint Guardrails, 7-Block Prompt, Beat Candidates & In-Place StoryPlacement Upgrade")

        // Check 33: Strict OmniVaultX Metadata Auto-Routing (OmniVaultX -> Vault, New -> Triage)
        let p33Project = try repo.createProject(name: "Verify AutoRoute 33", volume: "Vol 1", status: "Active")
        let p33ExistingChar = try repo.createCharacter(projectId: p33Project.id, name: "PresetOther", species: "Human", role: "Side")
        let p33VaultDir = tempRoot.appendingPathComponent("p33_vault", isDirectory: true)
        let p33DropDir = tempRoot.appendingPathComponent("p33_drop", isDirectory: true)
        try FileManager.default.createDirectory(at: p33VaultDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: p33DropDir, withIntermediateDirectories: true)

        // 1) Seed one existing OmniVaultX asset already in Vault to verify duplicate skip
        let p33DupVaultFile = p33VaultDir.appendingPathComponent("omni_duplicate.png")
        try writePlainPNG(at: p33DupVaultFile, width: 64, height: 64)
        let dupFP = ImageIntegrityEngine.computePixelFingerprint(url: p33DupVaultFile)
        let dupMeta = EmbeddedOmniVaultMetadata(id: "p33-existing-id", character: "PresetOther", tags: ["indoor"], pixelHash: dupFP.pixelHash)
        guard ImageIntegrityEngine.embedMetadata(into: p33DupVaultFile, payload: dupMeta) else {
            throw VerificationError.failed("Could not embed metadata in dup seed PNG")
        }
        let dupSHA = try ImageIntegrityEngine.computeFileSHA256(url: p33DupVaultFile)
        let dupAsset = VaultAsset(
            id: "p33-existing-id",
            shortId: "p33e",
            filename: "omni_duplicate.png",
            filePath: p33DupVaultFile.path,
            originalFilename: "omni_duplicate.png",
            originalSha256: dupSHA,
            currentSha256: dupSHA,
            pixelHash: dupFP.pixelHash,
            dhash: dupFP.dhash,
            width: dupFP.width,
            height: dupFP.height,
            fileSize: dupFP.fileSize,
            fileExtension: "png",
            characterId: p33ExistingChar.id,
            projectId: p33Project.id,
            tags: ["indoor"]
        )
        try repo.insertAsset(dupAsset)

        // Copy duplicate seed into drop folder
        let p33DropDupURL = p33DropDir.appendingPathComponent("omni_duplicate.png")
        try FileManager.default.copyItem(at: p33DupVaultFile, to: p33DropDupURL)

        // 2) Create curated OmniVaultX PNG referencing missing character "AutoCreatedHero" + exact 1:1 tags
        let p33CuratedURL = p33DropDir.appendingPathComponent("omni_curated.png")
        try writePlainPNG(at: p33CuratedURL, width: 88, height: 64)
        let curatedFP = ImageIntegrityEngine.computePixelFingerprint(url: p33CuratedURL)
        let curatedMeta = EmbeddedOmniVaultMetadata(
            id: "prev-id-1",
            character: "AutoCreatedHero",
            tags: ["outdoor", "action"],
            pixelHash: curatedFP.pixelHash
        )
        guard ImageIntegrityEngine.embedMetadata(into: p33CuratedURL, payload: curatedMeta) else {
            throw VerificationError.failed("Could not embed metadata in curated PNG")
        }

        // 3) Create fresh plain PNG (no OmniVaultX metadata) -> must remain in Triage with preset applied
        let p33FreshURL = p33DropDir.appendingPathComponent("fresh_raw.png")
        try writePlainPNG(at: p33FreshURL, width: 72, height: 96)

        let p33VaultAssets = try repo.fetchAssets(projectId: p33Project.id)
        let p33Chars = try repo.fetchCharacters(projectId: p33Project.id)
        let p33Tags = try repo.fetchTags()
        let p33CatMap = Dictionary(p33Tags.map { ($0.name.lowercased(), $0.category) }, uniquingKeysWith: { first, _ in first })

        let p33Analysis = await BatchImportEngine.analyzeTriageBatch(
            urls: [p33CuratedURL, p33DropDupURL, p33FreshURL],
            vaultIndex: VaultAssetHashIndex(assets: p33VaultAssets),
            presetCharacterId: p33ExistingChar.id,
            presetTags: ["should_not_apply"],
            availableTags: p33Tags,
            characters: p33Chars,
            tagCategoryMap: p33CatMap,
            autoRouteOmniVaultToVault: true
        )
        let p33Commit = BatchImportEngine.commitAutoRoutedOmniVaultItems(
            items: p33Analysis.items,
            repository: repo,
            projectId: p33Project.id,
            vaultRoot: p33VaultDir,
            existingCharacters: p33Chars,
            moveSource: false
        )

        guard p33Commit.importedAssets.count == 1,
              p33Commit.importedAssets[0].filename == "omni_curated.png",
              p33Commit.createdCharacters.count == 1,
              p33Commit.createdCharacters[0].name == "AutoCreatedHero",
              p33Commit.importedAssets[0].characterId == p33Commit.createdCharacters[0].id,
              Set(p33Commit.importedAssets[0].tags) == Set(["outdoor", "action"]),
              p33Commit.skippedOmniDuplicates == 1,
              p33Commit.remainingTriageItems.count == 1,
              p33Commit.remainingTriageItems[0].filename == "fresh_raw.png",
              p33Commit.remainingTriageItems[0].decision == .undecided,
              p33Commit.remainingTriageItems[0].assignedCharacterId == p33ExistingChar.id else {
            throw VerificationError.failed("Auto-route OmniVaultX import verification assertions failed")
        }

        try repo.deleteProject(id: p33Project.id)
        print("[PASS] 33. Strict OmniVaultX Metadata Auto-Routing: Auto-Vault 1:1 Tags/Char Creation, Dup Skip & Triage Separation")

        // 34. Story Board CRUD, Move Beat, Reorder Chapters & Scratchpad Promote
        let sbProj = try repo.createProject(name: "Story Board Builder Test", volume: "Vol. 01")
        let scratchCols = try repo.db.query(sql: "PRAGMA table_info(story_scratchpad_ideas);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1)
        }
        guard scratchCols.contains("project_id"),
              scratchCols.contains("estimated_pages") else {
            throw VerificationError.failed("story_scratchpad_ideas table schema missing expected columns")
        }

        let sbChA = try repo.createChapter(
            projectId: sbProj.id,
            title: "Chapter Alpha",
            colorHex: "#A52338",
            purpose: "Initial setup",
            targetPages: 8,
            includeStarterBeat: false
        )
        let sbChB = try repo.createChapter(
            projectId: sbProj.id,
            title: "Chapter Beta",
            colorHex: "#2563EB",
            purpose: "Rising stakes",
            targetPages: 12,
            includeStarterBeat: false
        )
        guard (try repo.fetchBeats(projectId: sbProj.id)).isEmpty else {
            throw VerificationError.failed("createChapter(includeStarterBeat: false) should not create a starter beat")
        }

        var updatedChA = sbChA
        updatedChA.title = "Chapter Alpha Revised"
        updatedChA.colorHex = "#059669"
        updatedChA.purpose = "Establish protagonist and inciting spark"
        updatedChA.targetPages = 14
        updatedChA.dialogueIdeas = "Lead: 'We leave at dusk.'"
        try repo.updateChapter(updatedChA)

        try repo.reorderChapters(projectId: sbProj.id, orderedIds: [sbChB.id, sbChA.id])
        let reorderedChapters = try repo.fetchChapters(projectId: sbProj.id)
        guard reorderedChapters.map(\.id) == [sbChB.id, sbChA.id],
              reorderedChapters[1].title == "Chapter Alpha Revised",
              reorderedChapters[1].colorHex == "#059669",
              reorderedChapters[1].purpose == "Establish protagonist and inciting spark",
              reorderedChapters[1].targetPages == 14,
              reorderedChapters[1].dialogueIdeas == "Lead: 'We leave at dusk.'" else {
            throw VerificationError.failed("updateChapter / reorderChapters persistence check failed")
        }

        var idea1 = try repo.createScratchpadIdea(
            projectId: sbProj.id,
            title: "Rooftop Confrontation",
            notes: "Windy rain, silhouette reveal",
            estimatedPages: 3
        )
        idea1.notes = "Windy rain, silhouette reveal, final warning"
        idea1.estimatedPages = 5
        try repo.updateScratchpadIdea(idea1)

        _ = try repo.createScratchpadIdea(
            projectId: sbProj.id,
            title: "Quiet Diner Epilogue",
            notes: "Two cups of coffee",
            estimatedPages: 2
        )

        let fetchedIdeasBefore = try repo.fetchScratchpadIdeas(projectId: sbProj.id)
        guard fetchedIdeasBefore.count == 2,
              fetchedIdeasBefore[0].notes == "Windy rain, silhouette reveal, final warning",
              fetchedIdeasBefore[0].estimatedPages == 5 else {
            throw VerificationError.failed("Scratchpad create/update/fetch failed")
        }

        let promotedBeat = try repo.promoteScratchpadIdeaToBeat(ideaId: idea1.id, targetChapterId: sbChA.id)
        let secondBeatA = try repo.createBeat(chapterId: sbChA.id, title: "Aftermath Briefing", description: "Plan next step", targetPages: 4)
        let ideasAfterPromote = try repo.fetchScratchpadIdeas(projectId: sbProj.id)
        guard ideasAfterPromote.count == 1,
              ideasAfterPromote[0].title == "Quiet Diner Epilogue",
              promotedBeat.chapterId == sbChA.id,
              promotedBeat.title == "Rooftop Confrontation",
              promotedBeat.description == "Windy rain, silhouette reveal, final warning",
              promotedBeat.targetPages == 5 else {
            throw VerificationError.failed("promoteScratchpadIdeaToBeat assertions failed")
        }

        try repo.moveBeat(beatId: promotedBeat.id, toChapterId: sbChB.id)
        let sbBeatsAfterMove = try repo.fetchBeats(projectId: sbProj.id)
        let beatsInChA = sbBeatsAfterMove.filter { $0.chapterId == sbChA.id }
        let beatsInChB = sbBeatsAfterMove.filter { $0.chapterId == sbChB.id }
        guard beatsInChA.count == 1,
              beatsInChA[0].id == secondBeatA.id,
              beatsInChA[0].sortOrder == 0,
              beatsInChB.count == 1,
              beatsInChB[0].id == promotedBeat.id,
              beatsInChB[0].sortOrder == 0 else {
            throw VerificationError.failed("moveBeat across chapters / source sort_order compaction failed")
        }

        try repo.deleteProject(id: sbProj.id)
        guard (try repo.fetchChapters(projectId: sbProj.id)).isEmpty,
              (try repo.fetchBeats(projectId: sbProj.id)).isEmpty,
              (try repo.fetchScratchpadIdeas(projectId: sbProj.id)).isEmpty else {
            throw VerificationError.failed("Project delete cascade cleanup failed for Story Board data")
        }
        print("[PASS] 34. Story Board CRUD, Move Beat, Reorder Chapters & Scratchpad Promote")

        // 35. Workspace 4 SceneLab: Isolated sl_* Schema, Input Analyzer, 14-Mode Pipeline, Rejection Suppression, Logic Checker & Export/Import
        let slTables = try repo.db.query(
            sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE 'sl_%';"
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        let slTableSet = Set(slTables)
        guard slTableSet.contains("sl_projects"),
              slTableSet.contains("sl_elements"),
              slTableSet.contains("sl_relationships"),
              slTableSet.contains("sl_dismissed_issues") else {
            throw VerificationError.failed("Missing one or more SceneLab sl_* SQLite tables: \(slTables)")
        }

        let slRawInput = "Futuristic factory. Anthro swine characters. Large industrial breeding machine. Tubes connected to different machinery. Cable motifs resembling tentacles. Feeding room. Egg production room. The protagonist gets pulled deeper into the factory."
        let slProj = try repo.createSceneLabProject(
            title: "Factory Verification Study",
            description: "Spec Section 30 verification",
            genre: "Speculative",
            initialIdeas: slRawInput,
            projectRules: "Keep room connections plausible"
        )
        let slAnalysis = SLInputAnalyzer.analyze(rawText: slProj.initialIdeas, projectId: slProj.id, existingElements: [])
        for el in slAnalysis.extractedElements {
            try repo.createSceneLabElement(el)
        }
        for rel in slAnalysis.inferredRelationships {
            try repo.createSceneLabRelationship(rel)
        }

        let slFetchedProj = (try repo.fetchSceneLabProjects(includeArchived: true)).first(where: { $0.id == slProj.id })
        let slExtracted = try repo.fetchSceneLabElements(projectId: slProj.id)
        let slRels = try repo.fetchSceneLabRelationships(projectId: slProj.id)
        guard slFetchedProj?.initialIdeas == slRawInput,
              slExtracted.count >= 5,
              slExtracted.contains(where: { $0.type == .setting }),
              slExtracted.contains(where: { $0.type == .mechanism }),
              slExtracted.contains(where: { $0.type == .location || $0.type == .motif }),
              !slRels.isEmpty else {
            throw VerificationError.failed("SceneLab input preservation or analyzer extraction assertions failed")
        }

        let slMech = slExtracted.first(where: { $0.type == .mechanism })
        let slControls = SLGenerationControls(preset: .balanced, creativity: 0.55, coherence: 0.70, novelty: 0.50, relevance: 0.75, suggestionCount: 5)
        let mechGen = await SLGenerationPipeline.generate(
            request: SLGenerationRequest(
                project: slProj,
                targetElement: slMech,
                allElements: slExtracted,
                relationships: slRels,
                mode: .mechanismExpansion,
                controls: slControls
            )
        )
        let conflictGen = await SLGenerationPipeline.generate(
            request: SLGenerationRequest(
                project: slProj,
                targetElement: slMech,
                allElements: slExtracted,
                relationships: slRels,
                mode: .conflict,
                controls: slControls
            )
        )
        guard mechGen.candidates.count >= 3,
              conflictGen.candidates.count >= 3,
              mechGen.candidates.allSatisfy({ $0.totalScore > 0 }) else {
            throw VerificationError.failed("SceneLab generation pipeline failed to return ranked candidates")
        }

        // Reject first candidate and ensure it is suppressed on re-generation
        let rejectedCandidate = mechGen.candidates[0]
        try repo.createSceneLabElement(
            SLStoryElement(
                projectId: slProj.id,
                name: rejectedCandidate.title,
                type: rejectedCandidate.suggestedType,
                description: rejectedCandidate.detail,
                parentId: slMech?.id,
                source: .generated,
                status: .rejected,
                generationMode: rejectedCandidate.mode.rawValue
            )
        )
        let afterRejectElements = try repo.fetchSceneLabElements(projectId: slProj.id)
        let regenAfterReject = await SLGenerationPipeline.generate(
            request: SLGenerationRequest(
                project: slProj,
                targetElement: slMech,
                allElements: afterRejectElements,
                relationships: slRels,
                mode: .mechanismExpansion,
                controls: slControls
            )
        )
        guard !regenAfterReject.candidates.contains(where: { $0.title == rejectedCandidate.title }) else {
            throw VerificationError.failed("Rejected SceneLab candidate reappeared during regeneration")
        }

        // Outline + Logic Checker
        let slIssues = SLLogicChecker.inspect(project: slProj, elements: afterRejectElements, relationships: slRels)
        guard !slIssues.isEmpty else {
            throw VerificationError.failed("SLLogicChecker should emit actionable non-empty observations")
        }

        // Export & Bundle Import + Duplicate + Cascade Delete
        let slMd = SLExportEngine.renderMarkdown(project: slProj, elements: afterRejectElements, relationships: slRels)
        let slTxt = SLExportEngine.renderPlainText(project: slProj, elements: afterRejectElements, relationships: slRels)
        let slJson = try SLExportEngine.encodeJSON(project: slProj, elements: afterRejectElements, relationships: slRels)
        let slDecoded = try SLExportEngine.decodeJSON(slJson)
        guard slMd.contains("# Project: Factory Verification Study"),
              slTxt.contains("Factory Verification Study"),
              slDecoded.project.id == slProj.id,
              slDecoded.elements.count == afterRejectElements.count else {
            throw VerificationError.failed("SceneLab export/decode round-trip check failed")
        }

        let slImported = try repo.importSceneLabBundle(slDecoded)
        let slDuplicated = try repo.duplicateSceneLabProject(id: slProj.id)
        guard (try repo.fetchSceneLabElements(projectId: slImported.id)).count == afterRejectElements.count,
              (try repo.fetchSceneLabElements(projectId: slDuplicated.id)).count == afterRejectElements.count else {
            throw VerificationError.failed("SceneLab bundle import or duplication count mismatch")
        }

        try repo.deleteSceneLabProject(id: slProj.id)
        try repo.deleteSceneLabProject(id: slImported.id)
        try repo.deleteSceneLabProject(id: slDuplicated.id)
        guard (try repo.fetchSceneLabElements(projectId: slProj.id)).isEmpty,
              (try repo.fetchSceneLabRelationships(projectId: slProj.id)).isEmpty else {
            throw VerificationError.failed("SceneLab project deletion cascade cleanup failed")
        }
        print("[PASS] 35. Workspace 4 SceneLab: Isolated sl_* Schema, Input Analyzer, 14-Mode Pipeline, Rejection Suppression, Logic Checker & Export/Import")

        // 36. Workspace 4 SceneLab Engines: Premise Roulette, Locks/Rerolls, Element Pools, 24 Modes, Scene Skeleton & 8-Step Sequence Chain
        let extraSlTables = try repo.db.query(
            sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('sl_pool_items', 'sl_premise_records', 'sl_generation_records');"
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        guard Set(extraSlTables).count == 3 else {
            throw VerificationError.failed("Missing SceneLab v2 SQLite tables: \(extraSlTables)")
        }

        let factoryLocCount = SLBuiltInPools.all.filter { $0.category == .factoryLocation }.count
        guard factoryLocCount == 37 else {
            throw VerificationError.failed("Expected 37 Factory Locations in SLBuiltInPools, got \(factoryLocCount)")
        }

        // Custom pool item persistence + exclusion + mergedCatalog
        let customPoolItem = SLPoolItem(
            id: "custom::test_pool_item",
            category: .custom,
            text: "Sub-level coolant siphon",
            tags: ["factory", "custom"],
            weight: 2.0,
            isBuiltIn: false
        )
        try repo.upsertSceneLabPoolItem(customPoolItem)
        let mergedPools = SLBuiltInPools.mergedCatalog(customAndOverrides: try repo.fetchSceneLabPoolOverrides())
        guard mergedPools.contains(where: { $0.id == customPoolItem.id }) else {
            throw VerificationError.failed("Custom SLPoolItem merge failed")
        }

        // Premise Roulette zero-input deterministic generation + lock + single-slot reroll + refinement
        let rouletteSeed: UInt64 = 42_4242
        let rollA = SLPremiseRouletteEngine.generate(
            inputText: "",
            mode: .randomEverything,
            outputType: .shortParagraph,
            controls: SLPremiseControls(resultsCount: 3),
            pools: mergedPools,
            baseSeed: rouletteSeed
        )
        let rollB = SLPremiseRouletteEngine.generate(
            inputText: "",
            mode: .randomEverything,
            outputType: .shortParagraph,
            controls: SLPremiseControls(resultsCount: 3),
            pools: mergedPools,
            baseSeed: rouletteSeed
        )
        guard rollA.count == 3,
              rollA[0].premiseText == rollB[0].premiseText,
              !rollA[0].characterSlot.isEmpty,
              !rollA[0].conflictSlot.isEmpty else {
            throw VerificationError.failed("Premise Roulette zero-input determinism check failed")
        }

        var lockedPremise = rollA[0]
        lockedPremise.lockedSlots = [.character]
        let rerolledPremise = SLPremiseRouletteEngine.reroll(
            record: lockedPremise,
            onlySlot: .conflict,
            controls: .normal,
            pools: mergedPools,
            seed: 987_654
        )
        guard rerolledPremise.characterSlot == lockedPremise.characterSlot,
              rerolledPremise.conflictSlot != lockedPremise.conflictSlot else {
            throw VerificationError.failed("Premise Roulette lock preservation / single-slot reroll check failed")
        }

        let refinedTwist = SLPremiseRouletteEngine.refine(
            record: rerolledPremise,
            refinement: .addTwist,
            controls: .normal,
            pools: mergedPools,
            seed: 111_222
        )
        let refinedSimple = SLPremiseRouletteEngine.refine(
            record: refinedTwist,
            refinement: .simplify,
            controls: .normal,
            pools: mergedPools,
            seed: 333_444
        )
        guard refinedTwist.twistSlot != rerolledPremise.twistSlot,
              refinedSimple.outputType == .oneLine else {
            throw VerificationError.failed("Premise Roulette refinement transformation check failed")
        }

        try repo.upsertSceneLabPremiseRecord(refinedTwist)
        guard (try repo.fetchSceneLabPremiseRecords()).contains(where: { $0.id == refinedTwist.id }) else {
            throw VerificationError.failed("Premise record SQLite persistence check failed")
        }

        // Verify all 24 Structure Builder modes, Scene Skeletons (3/5/7/9), 8-Step Sequence Chain & Continuity Snapshot
        let p36 = try repo.createSceneLabProject(
            title: "Structure v2 Check",
            initialIdeas: "Breeding facility with autonomous cables.",
            projectRules: "Keep airlocks sealed"
        )
        let p36Char = SLStoryElement(projectId: p36.id, name: "Supervisor", type: .character, status: .accepted)
        let p36Loc = SLStoryElement(projectId: p36.id, name: "Cable Room", type: .location, status: .accepted, isInOutline: true, outlineOrder: 0)
        try repo.createSceneLabElement(p36Char)
        try repo.createSceneLabElement(p36Loc)
        try repo.createSceneLabRelationship(SLRelationship(projectId: p36.id, sourceElementId: p36Char.id, targetElementId: p36Loc.id, type: .locatedIn))

        for mode in SLGenerationMode.allCases {
            let res = await SLGenerationPipeline.generate(
                request: SLGenerationRequest(
                    project: p36,
                    targetElement: p36Loc,
                    allElements: [p36Char, p36Loc],
                    relationships: [],
                    mode: mode,
                    controls: .balanced,
                    pools: mergedPools
                )
            )
            guard !res.candidates.isEmpty else {
                throw VerificationError.failed("Mode \(mode.rawValue) produced zero candidates")
            }
        }

        for preset in SLSceneBeatPreset.allCases {
            let skeleton = SLSceneSkeletonEngine.expand(
                anchor: p36Loc,
                customInput: "",
                preset: preset,
                project: p36,
                elements: [p36Char, p36Loc],
                pools: mergedPools
            )
            guard skeleton.count == preset.rawValue else {
                throw VerificationError.failed("Scene Skeleton count mismatch for preset \(preset.rawValue)")
            }
        }

        let seqChain = SLSequenceChainEngine.buildChain(
            anchor: p36Loc,
            customInput: "",
            project: p36,
            elements: [p36Char, p36Loc],
            pools: mergedPools
        )
        let continuity = SLLogicChecker.buildContinuitySnapshot(
            elements: [p36Char, p36Loc],
            relationships: try repo.fetchSceneLabRelationships(projectId: p36.id)
        )
        guard seqChain.count == 8,
              continuity.characterStates.first?.locationName == "Cable Room" else {
            throw VerificationError.failed("8-step Sequence Chain or Continuity Snapshot assertion failed")
        }

        try repo.upsertSceneLabGenerationRecord(SLGenerationRecord(projectId: p36.id, engineSource: "StructureBuilder", modeName: "Reversal", inputSummary: "Cable Room", outputTitle: "Hidden override", outputDetail: "Manual reset routed beneath floor panels."))
        try repo.deleteSceneLabPoolItem(id: customPoolItem.id)
        try repo.deleteSceneLabPremiseRecord(id: refinedTwist.id)
        try repo.deleteSceneLabProject(id: p36.id)
        print("[PASS] 36. Workspace 4 SceneLab Engines: Premise Roulette, Locks/Rerolls, Element Pools, 24 Modes, Scene Skeleton & 8-Step Sequence Chain")

        print("=== All 36 OmniVaultX Core Verification Checks Passed ===")
    }

    // MARK: - Test Image Generators

    private static func writePlainPNG(at url: URL, width: Int, height: Int) throws {
        let cgImage = try makeGradientCGImage(width: width, height: height)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw VerificationError.failed("Could not create PNG destination")
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw VerificationError.failed("Could not finalize plain PNG")
        }
    }

    private static func makeGradientCGImage(width: Int = 64, height: Int = 64) throws -> CGImage {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let idx = (y * width + x) * 4
                bytes[idx] = UInt8((x * 255) / max(1, width - 1))
                bytes[idx + 1] = UInt8((y * 180) / max(1, height - 1))
                bytes[idx + 2] = 64
                bytes[idx + 3] = 255
            }
        }
        guard let ctx = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ), let cgImage = ctx.makeImage() else {
            throw VerificationError.failed("Could not create test CGImage")
        }
        return cgImage
    }

    private static func createTestPNG(at url: URL, keyword: String, value: String) throws {
        let cgImage = try makeGradientCGImage()
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw VerificationError.failed("Could not create PNG destination")
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw VerificationError.failed("Could not finalize test PNG")
        }

        // Inject a tEXt prompt chunk to simulate ComfyUI/WebUI output
        let pngData = try Data(contentsOf: url)
        var payload = Data()
        payload.append(contentsOf: keyword.utf8)
        payload.append(0x00)
        payload.append(contentsOf: value.utf8)
        var typeAndData = Data("tEXt".utf8)
        typeAndData.append(payload)
        let lenBE = UInt32(payload.count).bigEndian
        let crcVal: UInt32 = typeAndData.withUnsafeBytes { buf in
            UInt32(zlib.crc32(0, buf.bindMemory(to: Bytef.self).baseAddress, uInt(buf.count)))
        }
        let crcBE = crcVal.bigEndian
        var chunk = Data()
        withUnsafeBytes(of: lenBE) { chunk.append(contentsOf: $0) }
        chunk.append(typeAndData)
        withUnsafeBytes(of: crcBE) { chunk.append(contentsOf: $0) }

        var combined = Data(pngData.prefix(33))
        combined.append(chunk)
        combined.append(pngData.suffix(from: 33))
        try combined.write(to: url, options: .atomic)
    }

    private static func createTestJPEG(at url: URL, userComment: String) throws {
        let cgImage = try makeGradientCGImage()
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw VerificationError.failed("Could not create JPEG destination")
        }
        let props: [CFString: Any] = [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifUserComment: userComment
            ]
        ]
        CGImageDestinationAddImage(dest, cgImage, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            throw VerificationError.failed("Could not finalize test JPEG")
        }
    }

    private static func writeTestPDF(at url: URL, pageCount: Int) throws {
        var box = CGRect(x: 0, y: 0, width: 400, height: 600)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else {
            throw VerificationError.failed("Could not create test PDF context")
        }
        for idx in 0..<pageCount {
            ctx.beginPDFPage(nil)
            let shade = CGFloat(idx + 1) / CGFloat(max(1, pageCount + 1))
            ctx.setFillColor(red: 0.75 * shade, green: 0.2, blue: 0.3, alpha: 1.0)
            ctx.fill(CGRect(x: 24, y: 24, width: 352, height: 552))
            ctx.endPDFPage()
        }
        ctx.closePDF()
    }
}
