import Foundation
import SwiftUI
import AppKit

extension VaultStore {

    // MARK: - External Edit Detection, Edit in Affinity & Replace File

    private func appDisplayName(at appURL: URL, fallback: String? = nil) -> String {
        Bundle(url: appURL)?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle(url: appURL)?.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? fallback
            ?? appURL.deletingPathExtension().lastPathComponent
    }

    public var customExternalEditorApp: (name: String, url: URL)? {
        let trimmed = externalEditorAppPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, FileManager.default.fileExists(atPath: trimmed) else {
            return nil
        }
        let appURL = URL(fileURLWithPath: trimmed)
        return (appDisplayName(at: appURL), appURL)
    }

    public var autoDetectedAffinityApp: (name: String, url: URL)? {
        let bundleCandidates: [(id: String, fallbackName: String)] = [
            ("com.seriflabs.affinityphoto2", "Affinity Photo 2"),
            ("com.seriflabs.affinityphoto", "Affinity Photo"),
            ("com.canva.affinity", "Affinity"),
            ("com.seriflabs.affinity", "Affinity"),
            ("com.seriflabs.affinitydesigner2", "Affinity Designer 2"),
            ("com.seriflabs.affinitydesigner", "Affinity Designer"),
            ("com.seriflabs.affinitypublisher2", "Affinity Publisher 2"),
            ("com.seriflabs.affinitypublisher", "Affinity Publisher")
        ]
        for candidate in bundleCandidates {
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: candidate.id) {
                return (appDisplayName(at: appURL, fallback: candidate.fallbackName), appURL)
            }
        }
        let pathCandidates = [
            "/Applications/Affinity Photo 2.app",
            "/Applications/Affinity.app",
            "/Applications/Affinity Designer 2.app",
            "/Applications/Affinity Publisher 2.app"
        ]
        for path in pathCandidates where FileManager.default.fileExists(atPath: path) {
            let url = URL(fileURLWithPath: path)
            return (appDisplayName(at: url), url)
        }
        return nil
    }

    public var detectedAffinityApp: (name: String, url: URL)? {
        customExternalEditorApp ?? autoDetectedAffinityApp
    }

    public var resolvedExternalEditorApp: (name: String, url: URL, isCustom: Bool)? {
        if let custom = customExternalEditorApp {
            return (custom.name, custom.url, true)
        }
        if let detected = autoDetectedAffinityApp {
            return (detected.name, detected.url, false)
        }
        return nil
    }

    public var externalEditorPathDisplay: String {
        let custom = externalEditorAppPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            if FileManager.default.fileExists(atPath: custom) {
                return custom
            }
            return "\(custom) (not found on disk)"
        }
        if let detected = autoDetectedAffinityApp {
            return detected.url.path
        }
        return "Auto-Detect (no Affinity or graphic software found)"
    }

    public func chooseExternalEditorApp() {
        let panel = NSOpenPanel()
        panel.title = "Choose Affinity or Graphic Design Software"
        panel.message = "Select the .app bundle used to edit pages and open linked Affinity project files."
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.allowedContentTypes = [.application]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        externalEditorAppPath = url.path
        let name = appDisplayName(at: url)
        showToast("Graphic editor set to '\(name)'.")
    }

    public func resetExternalEditorApp() {
        externalEditorAppPath = ""
        showToast("Graphic editor reset to Auto-Detect.")
    }

    public var externalEditorButtonTitle: String {
        if let app = detectedAffinityApp {
            return "Edit in \(app.name)"
        }
        return "Open in External Editor"
    }

    public func editAssetInAffinity(_ asset: VaultAsset) {
        guard FileManager.default.fileExists(atPath: asset.filePath) else {
            showToast("Image file missing on disk.")
            return
        }
        if let app = detectedAffinityApp {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open([asset.fileURL], withApplicationAt: app.url, configuration: config) { [weak self] _, error in
                if let error {
                    Task { @MainActor [weak self] in
                        self?.showToast("Could not open in \(app.name): \(error.localizedDescription)")
                    }
                }
            }
        } else {
            NSWorkspace.shared.open(asset.fileURL)
        }
    }

    public func openReplaceFilePicker(for asset: VaultAsset) {
        let panel = NSOpenPanel()
        panel.title = "Replace Image File for '\(asset.filename)'"
        panel.message = "All tags, character links, AI prompt, and Story placements will be preserved."
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url {
            replaceAssetFile(asset, with: url)
        }
    }

    public func replaceAssetFile(_ asset: VaultAsset, with sourceURL: URL) {
        let fm = FileManager.default
        guard sourceURL.path != asset.filePath else {
            showToast("Selected file is already the current Vault image.")
            return
        }
        guard AffinitySyncEngine.isReadableImage(url: sourceURL) else {
            showToast("Selected file is not a readable image.")
            return
        }

        let sourceExt = sourceURL.pathExtension.isEmpty ? asset.fileExtension : sourceURL.pathExtension.lowercased()
        let oldExt = (asset.fileExtension.isEmpty ? asset.fileURL.pathExtension : asset.fileExtension).lowercased()
        let destDir = asset.fileURL.deletingLastPathComponent()
        try? fm.createDirectory(at: destDir, withIntermediateDirectories: true)

        let destURL: URL
        let tempCopy = destDir.appendingPathComponent(".\(UUID().uuidString)_replace.\(sourceExt)")

        do {
            if sourceExt == oldExt && fm.fileExists(atPath: asset.fileURL.path) {
                destURL = asset.fileURL
                try fm.copyItem(at: sourceURL, to: tempCopy)
                _ = try fm.replaceItemAt(destURL, withItemAt: tempCopy)
            } else {
                let baseName = (asset.filename as NSString).deletingPathExtension
                let candidateName = sourceExt.isEmpty ? baseName : "\(baseName).\(sourceExt)"
                destURL = Self.uniqueDestinationURL(in: destDir, filename: candidateName)
                try fm.copyItem(at: sourceURL, to: destURL)
                if destURL.path != asset.filePath && fm.fileExists(atPath: asset.filePath) {
                    try? fm.removeItem(at: asset.fileURL)
                }
            }

            let fp = ImageIntegrityEngine.computePixelFingerprint(url: destURL)
            if autoEmbedMetadataOnCommit {
                let charName = characterName(for: asset.characterId)
                let payload = EmbeddedOmniVaultMetadata(
                    id: asset.id,
                    character: charName,
                    tags: asset.tags,
                    pixelHash: fp.pixelHash
                )
                _ = ImageIntegrityEngine.embedMetadata(into: destURL, payload: payload)
            }

            let finalSha = (try? ImageIntegrityEngine.computeFileSHA256(url: destURL)) ?? asset.currentSha256
            let finalSize = AffinitySyncEngine.fileStat(url: destURL)?.size ?? fp.fileSize
            try repository.updateAssetFileMetrics(
                assetId: asset.id,
                filename: destURL.lastPathComponent,
                filePath: destURL.path,
                fileExtension: sourceExt,
                currentSha256: finalSha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                width: fp.width,
                height: fp.height,
                fileSize: finalSize
            )

            var updatedAsset = asset
            updatedAsset.filename = destURL.lastPathComponent
            updatedAsset.filePath = destURL.path
            updatedAsset.fileExtension = sourceExt
            updatedAsset.currentSha256 = finalSha
            updatedAsset.pixelHash = fp.pixelHash
            updatedAsset.dhash = fp.dhash
            updatedAsset.width = fp.width
            updatedAsset.height = fp.height
            updatedAsset.fileSize = finalSize

            let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
            AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updatedAsset, exportRoot: exportRoot)

            ThumbnailCache.shared.invalidate(key: asset.id)
            lastSeenVaultSignatures[asset.id] = ThumbnailCache.fileSignature(for: destURL)
            reloadAll()
            if quickLookAsset?.id == asset.id {
                quickLookAsset = self.asset(forId: asset.id)
            }
            ThumbnailCache.postChangeNotification(
                assetIds: [asset.id],
                filePaths: [asset.filePath, destURL.path]
            )
            showToast("Replaced '\(destURL.lastPathComponent)' — tags & Story placements preserved.")
        } catch {
            try? fm.removeItem(at: tempCopy)
            showToast("Replace failed: \(error.localizedDescription)")
        }
    }

    public func syncExternalFileChanges(silentIfNone: Bool = true, force: Bool = false) {
        guard !isSyncingExternalChanges else { return }
        if !force && Date().timeIntervalSince(lastExternalSyncTime) < 0.8 {
            return
        }

        isSyncingExternalChanges = true
        isRefreshingExternalChanges = true
        lastExternalSyncTime = Date()

        let currentAssets = assets
        let currentChars = characters
        let currentProject = selectedProject
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
        let shouldEmbed = autoEmbedMetadataOnCommit
        let knownSigs = lastSeenVaultSignatures
        let repo = repository

        Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                () -> (pulledIds: Set<String>, vaultEditedIds: Set<String>, changedPaths: Set<String>, updatedSigs: [String: String]) in
                let fm = FileManager.default

                // Phase A: Pull diverged Affinity folder edits back into the Vault
                let phaseA: (pulledIds: Set<String>, changedPaths: Set<String>, updatedSigs: [String: String])
                if let project = currentProject {
                    phaseA = Self.pullDivergedAffinityEdits(
                        project: project,
                        exportRoot: exportRoot,
                        assets: currentAssets,
                        characters: currentChars,
                        shouldEmbed: shouldEmbed,
                        repository: repo
                    )
                } else {
                    phaseA = ([], [], [:])
                }

                // Phase B: Scan direct Vault file modifications
                let charsById = Dictionary(uniqueKeysWithValues: currentChars.map { ($0.id, $0.name) })
                var vaultEditedIds: Set<String> = []
                var changedPaths = phaseA.changedPaths
                var updatedSigs = phaseA.updatedSigs

                for asset in currentAssets where !phaseA.pulledIds.contains(asset.id) {
                    guard fm.fileExists(atPath: asset.filePath) else { continue }
                    let sig = ThumbnailCache.fileSignature(for: asset.fileURL)
                    updatedSigs[asset.id] = sig

                    let candidateChanged: Bool
                    if let prev = knownSigs[asset.id] {
                        candidateChanged = (prev != sig)
                    } else if let stat = AffinitySyncEngine.fileStat(url: asset.fileURL) {
                        candidateChanged = (stat.size != asset.fileSize) || (Double(stat.mtimeMs) / 1000.0 > asset.updatedAt + 0.5)
                    } else {
                        candidateChanged = false
                    }

                    guard candidateChanged,
                          AffinitySyncEngine.isReadableImage(url: asset.fileURL),
                          let diskSha = try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL),
                          diskSha != asset.currentSha256 else {
                        continue
                    }

                    let fp = ImageIntegrityEngine.computePixelFingerprint(url: asset.fileURL)
                    if shouldEmbed {
                        let existingMeta = ImageIntegrityEngine.extractMetadata(from: asset.fileURL).embeddedMeta
                        if existingMeta == nil || existingMeta?.id != asset.id || existingMeta?.pixelHash != fp.pixelHash {
                            let charName = asset.characterId.flatMap { charsById[$0] }
                            let payload = EmbeddedOmniVaultMetadata(
                                id: asset.id,
                                character: charName,
                                tags: asset.tags,
                                pixelHash: fp.pixelHash
                            )
                            _ = ImageIntegrityEngine.embedMetadata(into: asset.fileURL, payload: payload)
                        }
                    }

                    let finalSha = (try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL)) ?? diskSha
                    let finalSize = AffinitySyncEngine.fileStat(url: asset.fileURL)?.size ?? fp.fileSize
                    do {
                        try repo.updateAssetFileMetrics(
                            assetId: asset.id,
                            filename: asset.filename,
                            filePath: asset.filePath,
                            fileExtension: asset.fileExtension,
                            currentSha256: finalSha,
                            pixelHash: fp.pixelHash,
                            dhash: fp.dhash,
                            width: fp.width,
                            height: fp.height,
                            fileSize: finalSize
                        )
                        var updatedAsset = asset
                        updatedAsset.currentSha256 = finalSha
                        updatedAsset.pixelHash = fp.pixelHash
                        updatedAsset.dhash = fp.dhash
                        updatedAsset.width = fp.width
                        updatedAsset.height = fp.height
                        updatedAsset.fileSize = finalSize
                        AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updatedAsset, exportRoot: exportRoot)

                        ThumbnailCache.shared.invalidate(key: asset.id)
                        vaultEditedIds.insert(asset.id)
                        changedPaths.insert(asset.filePath)
                        updatedSigs[asset.id] = ThumbnailCache.fileSignature(for: asset.fileURL)
                    } catch {
                        continue
                    }
                }

                return (phaseA.pulledIds, vaultEditedIds, changedPaths, updatedSigs)
            }.value

            for (k, v) in outcome.updatedSigs {
                lastSeenVaultSignatures[k] = v
            }
            isSyncingExternalChanges = false
            isRefreshingExternalChanges = false

            let allChangedIds = outcome.pulledIds.union(outcome.vaultEditedIds)
            if !allChangedIds.isEmpty {
                reloadAll()
                if let ql = quickLookAsset, allChangedIds.contains(ql.id) {
                    quickLookAsset = asset(forId: ql.id)
                }
                ThumbnailCache.postChangeNotification(assetIds: allChangedIds, filePaths: outcome.changedPaths)

                if !outcome.pulledIds.isEmpty && !outcome.vaultEditedIds.isEmpty {
                    showToast("Synced \(outcome.pulledIds.count) Affinity edit(s) & refreshed \(outcome.vaultEditedIds.count) Vault image(s).")
                } else if !outcome.pulledIds.isEmpty {
                    showToast("Synced \(outcome.pulledIds.count) edit(s) from Affinity into Vault.")
                } else {
                    showToast("Refreshed \(outcome.vaultEditedIds.count) externally modified image(s).")
                }
            } else if !silentIfNone {
                ThumbnailCache.postChangeNotification(assetIds: nil, filePaths: nil)
                showToast("All images up to date.")
            }
        }
    }

    nonisolated private static func pullDivergedAffinityEdits(
        project: ComicProject,
        exportRoot: URL,
        assets: [VaultAsset],
        characters: [VaultCharacter],
        shouldEmbed: Bool,
        repository: VaultRepository
    ) -> (pulledIds: Set<String>, changedPaths: Set<String>, updatedSigs: [String: String]) {
        let fm = FileManager.default
        let assetsById = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let charsById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0.name) })
        let diverged = AffinitySyncEngine.detectDivergedEdits(
            exportRoot: exportRoot,
            project: project,
            assetsById: assetsById
        )

        var pulledIds: Set<String> = []
        var changedPaths: Set<String> = []
        var updatedSigs: [String: String] = [:]

        for edit in diverged {
            guard let asset = assetsById[edit.assetId] else { continue }
            let vaultDir = asset.fileURL.deletingLastPathComponent()
            try? fm.createDirectory(at: vaultDir, withIntermediateDirectories: true)
            let ext = asset.fileURL.pathExtension
            let tempCopy = vaultDir.appendingPathComponent(".\(UUID().uuidString)_pull.\(ext)")

            do {
                try fm.copyItem(at: edit.affinityFileURL, to: tempCopy)
                if fm.fileExists(atPath: asset.filePath) {
                    _ = try fm.replaceItemAt(asset.fileURL, withItemAt: tempCopy)
                } else {
                    try fm.moveItem(at: tempCopy, to: asset.fileURL)
                }

                let fp = ImageIntegrityEngine.computePixelFingerprint(url: asset.fileURL)
                if shouldEmbed {
                    let charName = asset.characterId.flatMap { charsById[$0] }
                    let payload = EmbeddedOmniVaultMetadata(
                        id: asset.id,
                        character: charName,
                        tags: asset.tags,
                        pixelHash: fp.pixelHash
                    )
                    _ = ImageIntegrityEngine.embedMetadata(into: asset.fileURL, payload: payload)
                }

                let finalSha = (try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL)) ?? edit.affinitySha256
                let finalSize = AffinitySyncEngine.fileStat(url: asset.fileURL)?.size ?? fp.fileSize
                try repository.updateAssetFileMetrics(
                    assetId: asset.id,
                    filename: asset.filename,
                    filePath: asset.filePath,
                    fileExtension: asset.fileExtension,
                    currentSha256: finalSha,
                    pixelHash: fp.pixelHash,
                    dhash: fp.dhash,
                    width: fp.width,
                    height: fp.height,
                    fileSize: finalSize
                )

                AffinitySyncEngine.recordPulledEdit(
                    edit,
                    exportRoot: exportRoot,
                    vaultFilePath: asset.fileURL.path
                )
                ThumbnailCache.shared.invalidate(key: asset.id)
                pulledIds.insert(asset.id)
                changedPaths.insert(asset.filePath)
                updatedSigs[asset.id] = ThumbnailCache.fileSignature(for: asset.fileURL)
            } catch {
                try? fm.removeItem(at: tempCopy)
            }
        }

        return (pulledIds, changedPaths, updatedSigs)
    }

    @discardableResult
    private func pullDivergedAffinityEditsNow() -> Int {
        guard let project = selectedProject else { return 0 }
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
        let res = Self.pullDivergedAffinityEdits(
            project: project,
            exportRoot: exportRoot,
            assets: assets,
            characters: characters,
            shouldEmbed: autoEmbedMetadataOnCommit,
            repository: repository
        )
        for (k, v) in res.updatedSigs {
            lastSeenVaultSignatures[k] = v
        }
        if !res.pulledIds.isEmpty {
            reloadAll()
            if let ql = quickLookAsset, res.pulledIds.contains(ql.id) {
                quickLookAsset = asset(forId: ql.id)
            }
            ThumbnailCache.postChangeNotification(assetIds: res.pulledIds, filePaths: res.changedPaths)
        }
        return res.pulledIds.count
    }

    public func syncChapterToAffinity(_ chapter: StoryChapter) {
        let pulledCount = pullDivergedAffinityEditsNow()
        guard let project = selectedProject,
              let chapterIndex = storyChapters.firstIndex(where: { $0.id == chapter.id }) else { return }
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
        let chBeats = beats(forChapterId: chapter.id)
        let placementsByBeat = Dictionary(grouping: storyPlacements, by: \.beatId)

        do {
            let res = try AffinitySyncEngine.syncChapter(
                exportRoot: exportRoot,
                project: project,
                chapter: chapter,
                chapterIndex: chapterIndex,
                beats: chBeats,
                placementsByBeat: placementsByBeat,
                assetsById: assetsById
            )
            let pullNote = pulledCount > 0 ? " (pulled \(pulledCount) Affinity edit\(pulledCount == 1 ? "" : "s") first)" : ""
            showToast("Synced \(res.syncedCount) images to \(res.folderURL.lastPathComponent)\(pullNote).")
        } catch {
            showToast("Affinity sync error: \(error.localizedDescription)")
        }
    }

    public func syncAllChaptersToAffinity() {
        let pulledCount = pullDivergedAffinityEditsNow()
        guard let project = selectedProject, !storyChapters.isEmpty else {
            showToast("No chapters to sync yet.")
            return
        }
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
        let placementsByBeat = Dictionary(grouping: storyPlacements, by: \.beatId)

        var totalSynced = 0
        var chapterCount = 0
        do {
            for (idx, chapter) in storyChapters.enumerated() {
                let res = try AffinitySyncEngine.syncChapter(
                    exportRoot: exportRoot,
                    project: project,
                    chapter: chapter,
                    chapterIndex: idx,
                    beats: beats(forChapterId: chapter.id),
                    placementsByBeat: placementsByBeat,
                    assetsById: assetsById
                )
                totalSynced += res.syncedCount
                chapterCount += 1
            }
            let pullNote = pulledCount > 0 ? " (pulled \(pulledCount) Affinity edit\(pulledCount == 1 ? "" : "s") first)" : ""
            showToast("Synced \(totalSynced) images across \(chapterCount) chapter folder(s)\(pullNote).")
        } catch {
            showToast("Affinity sync error: \(error.localizedDescription)")
        }
    }
}
