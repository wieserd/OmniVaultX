import Foundation
import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
public final class Workspace3Store: ObservableObject {
    public unowned let vaultStore: VaultStore
    public unowned let w2Store: Workspace2Store
    public var repository: VaultRepository { vaultStore.repository }

    // MARK: - Published State

    @Published public var chapterGuardrails: [W3ChapterGuardrail] = []
    @Published public var beatSpecs: [W3BeatSpec] = []
    @Published public var beatCandidates: [W3BeatCandidate] = []

    // MARK: - Selection & Mode State

    @Published public var selectedCandidateId: String? = nil
    @Published public var compareCandidateIds: [String] = []
    @Published public var isCompareMode: Bool = false
    @Published public var isBeatCandidatesMode: Bool = false

    private var cancellables: Set<AnyCancellable> = []
    private var lastLoadedProjectId: String? = nil
    private var isReloading: Bool = false

    // MARK: - Init

    public init(vaultStore: VaultStore, w2Store: Workspace2Store) {
        self.vaultStore = vaultStore
        self.w2Store = w2Store
        bindStores()
        reload()
    }

    private func bindStores() {
        vaultStore.$selectedProjectId
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)

        vaultStore.$storyChapters
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)

        vaultStore.$storyBeats
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)

        vaultStore.$selectedBeatId
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.syncCandidateSelectionForCurrentBeat() }
            .store(in: &cancellables)
    }

    // MARK: - Lookups & Reports

    public var activeProject: ComicProject? {
        vaultStore.selectedProject
    }

    public var chapterGuardrailsById: [String: W3ChapterGuardrail] {
        Dictionary(uniqueKeysWithValues: chapterGuardrails.map { ($0.chapterId, $0) })
    }

    public var beatSpecsById: [String: W3BeatSpec] {
        Dictionary(uniqueKeysWithValues: beatSpecs.map { ($0.beatId, $0) })
    }

    public var beatCandidatesByBeatId: [String: [W3BeatCandidate]] {
        Dictionary(grouping: beatCandidates, by: \.beatId)
            .mapValues { list in
                list.sorted { lhs, rhs in
                    if lhs.versionNumber != rhs.versionNumber { return lhs.versionNumber > rhs.versionNumber }
                    return lhs.createdAt > rhs.createdAt
                }
            }
    }

    public func candidates(forBeatId beatId: String) -> [W3BeatCandidate] {
        beatCandidatesByBeatId[beatId] ?? []
    }

    public func selectedCandidate(forBeatId beatId: String) -> W3BeatCandidate? {
        candidates(forBeatId: beatId).first(where: \.isSelected)
    }

    public var activeSelectedCandidate: W3BeatCandidate? {
        if let cid = selectedCandidateId,
           let match = beatCandidates.first(where: { $0.id == cid }) {
            return match
        }
        if let beat = vaultStore.selectedBeat {
            return selectedCandidate(forBeatId: beat.id) ?? candidates(forBeatId: beat.id).first
        }
        return nil
    }

    public func guardrail(forChapterId chapterId: String) -> W3ChapterGuardrail {
        if let existing = chapterGuardrailsById[chapterId] {
            return existing
        }
        let cfg = w2Store.projectConfig
        return W3ChapterGuardrail(
            chapterId: chapterId,
            projectId: activeProject?.id ?? "",
            standardMaxPages: cfg.defaultPagesPerChapter,
            hardWarnMaxPages: cfg.softWarnMaxPagesPerChapter
        )
    }

    public func beatSpec(for beat: StoryBeat) -> W3BeatSpec {
        if let existing = beatSpecsById[beat.id] {
            return existing
        }
        let placedPrimaryChar = vaultStore.placements(forBeatId: beat.id)
            .compactMap { vaultStore.assetsById[$0.assetId]?.characterId }
            .first
        return W3BeatSpec(
            beatId: beat.id,
            projectId: activeProject?.id ?? "",
            primaryCharacterId: placedPrimaryChar,
            sceneDescription: beat.description
        )
    }

    public var tMinus14Status: W2TMinus14Status {
        Workspace3GuardrailsEngine.evaluateTMinus14(
            plannedPublishDate: vaultStore.projectPublishPlan.plannedPublishDate,
            config: activeProject != nil ? w2Store.projectConfig : nil
        )
    }

    public var guardrailsReport: W3GuardrailsReport {
        var beatsByChapter: [String: [StoryBeat]] = [:]
        for ch in vaultStore.storyChapters {
            beatsByChapter[ch.id] = vaultStore.beats(forChapterId: ch.id)
        }
        var placementsByBeat: [String: [StoryPlacement]] = [:]
        for beat in vaultStore.storyBeats {
            placementsByBeat[beat.id] = vaultStore.placements(forBeatId: beat.id)
        }
        return Workspace3GuardrailsEngine.buildReport(
            chapters: vaultStore.storyChapters,
            beatsByChapterId: beatsByChapter,
            placementsByBeatId: placementsByBeat,
            assetsById: vaultStore.assetsById,
            characters: vaultStore.characters,
            characterProfilesById: w2Store.characterProfilesById,
            guardrailsByChapterId: chapterGuardrailsById,
            specsByBeatId: beatSpecsById,
            config: activeProject != nil ? w2Store.projectConfig : nil,
            publishPlan: vaultStore.projectPublishPlan
        )
    }

    public func warnings(for beat: StoryBeat) -> [W3BeatWarning] {
        let chapterBeats = vaultStore.beats(forChapterId: beat.chapterId)
        let idx = chapterBeats.firstIndex(where: { $0.id == beat.id }) ?? 0
        let placedAssets = vaultStore.placements(forBeatId: beat.id).compactMap { vaultStore.assetsById[$0.assetId] }
        return Workspace3GuardrailsEngine.warnings(
            for: beat,
            beatIndex: idx,
            spec: beatSpecsById[beat.id],
            placedAssets: placedAssets
        )
    }

    public func assembledPrompt(for beat: StoryBeat) -> W2AssembledPrompt {
        let chapterBeats = vaultStore.beats(forChapterId: beat.chapterId)
        let idx = chapterBeats.firstIndex(where: { $0.id == beat.id }) ?? 0
        let spec = beatSpec(for: beat)
        let adaptedPage = spec.toW2PageAdapter(for: beat, chapterPageIndex: idx)
        let primaryChar = adaptedPage.primaryCharacterId.flatMap { vaultStore.charactersById[$0] }
        let primaryProfile = adaptedPage.primaryCharacterId.flatMap { w2Store.characterProfilesById[$0] }
        let secondaryNames = adaptedPage.secondaryCharacterIds.compactMap { vaultStore.charactersById[$0]?.name }
        return Workspace2PromptBuilder.build(
            page: adaptedPage,
            projectConfig: w2Store.projectConfig,
            primaryCharacterProfile: primaryProfile,
            primaryCharacter: primaryChar,
            secondaryCharacterNames: secondaryNames
        )
    }

    // MARK: - Reload

    public func reload() {
        guard !isReloading else { return }
        isReloading = true
        defer { isReloading = false }

        guard let project = activeProject else {
            lastLoadedProjectId = nil
            chapterGuardrails = []
            beatSpecs = []
            beatCandidates = []
            selectedCandidateId = nil
            compareCandidateIds = []
            isCompareMode = false
            return
        }

        let projectChanged = (lastLoadedProjectId != project.id)
        lastLoadedProjectId = project.id
        if projectChanged {
            selectedCandidateId = nil
            compareCandidateIds = []
            isCompareMode = false
            isBeatCandidatesMode = false
        }

        do {
            chapterGuardrails = try repository.fetchW3ChapterGuardrails(projectId: project.id)
            beatSpecs = try repository.fetchW3BeatSpecs(projectId: project.id)
            beatCandidates = try repository.fetchW3BeatCandidates(projectId: project.id)
            syncCandidateSelectionForCurrentBeat()
        } catch {
            vaultStore.showToast("Workspace 3 load error: \(error.localizedDescription)")
        }
    }

    private func syncCandidateSelectionForCurrentBeat() {
        let validIds = Set(beatCandidates.map(\.id))
        compareCandidateIds = compareCandidateIds.filter { validIds.contains($0) }
        guard let beat = vaultStore.selectedBeat else {
            selectedCandidateId = nil
            return
        }
        let beatList = candidates(forBeatId: beat.id)
        if let current = selectedCandidateId, beatList.contains(where: { $0.id == current }) {
            return
        }
        selectedCandidateId = selectedCandidate(forBeatId: beat.id)?.id ?? beatList.first?.id
    }

    // MARK: - Mutations

    public func saveChapterGuardrail(_ guardrail: W3ChapterGuardrail) {
        do {
            try repository.upsertW3ChapterGuardrail(guardrail)
            reload()
            vaultStore.showToast("Saved chapter guardrail.")
        } catch {
            vaultStore.showToast("Guardrail save error: \(error.localizedDescription)")
        }
    }

    public func saveBeatSpec(_ spec: W3BeatSpec, showConfirmation: Bool = true) {
        do {
            try repository.upsertW3BeatSpec(spec)
            reload()
            if showConfirmation {
                vaultStore.showToast("Saved beat prompt specification.")
            }
        } catch {
            vaultStore.showToast("Beat spec error: \(error.localizedDescription)")
        }
    }

    public func copyPromptToPasteboard(for beat: StoryBeat) {
        let prompt = assembledPrompt(for: beat)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt.finalText, forType: .string)
        vaultStore.showToast("Copied 7-block prompt for '\(beat.title)'.")
    }

    // MARK: - Candidates (Non-Destructive Versioning + Real Placement Integration)

    public func selectCandidate(_ candidateId: String?) {
        selectedCandidateId = candidateId
    }

    public func toggleCompareCandidate(_ candidateId: String) {
        if let idx = compareCandidateIds.firstIndex(of: candidateId) {
            compareCandidateIds.remove(at: idx)
        } else if compareCandidateIds.count < 4 {
            compareCandidateIds.append(candidateId)
        } else {
            vaultStore.showToast("Compare mode supports up to 4 candidates at once.")
        }
    }

    public func openCandidateFilePicker(for beat: StoryBeat) {
        let panel = NSOpenPanel()
        panel.title = "Import Candidate Versions for '\(beat.title)'"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            importCandidateFiles(urls: panel.urls, for: beat)
        }
    }

    public func importCandidateFiles(urls: [URL], for beat: StoryBeat) {
        guard let project = activeProject else { return }
        let validURLs = Workspace2Store.filterSupportedImageURLs(urls)
        guard !validURLs.isEmpty else {
            vaultStore.showToast("No supported image files found.")
            return
        }

        let chapterTitle = vaultStore.storyChapters.first(where: { $0.id == beat.chapterId })?.title ?? "chapter"
        let chSlug = ImageIntegrityEngine.slugify(chapterTitle)
        let beatSlug = ImageIntegrityEngine.slugify(beat.title)
        let candidateDir = vaultStore.projectVaultDirectory(for: project)
            .appendingPathComponent("Workspace3", isDirectory: true)
            .appendingPathComponent("Candidates", isDirectory: true)
            .appendingPathComponent(chSlug.isEmpty ? beat.chapterId : chSlug, isDirectory: true)
            .appendingPathComponent(beatSlug.isEmpty ? beat.id : beatSlug, isDirectory: true)
        try? FileManager.default.createDirectory(at: candidateDir, withIntermediateDirectories: true)

        let spec = beatSpec(for: beat)
        let assembledPromptText = assembledPrompt(for: beat).finalText
        var created: [W3BeatCandidate] = []

        for sourceURL in validURLs {
            let asset = w2Store.importFileAsVaultAsset(
                sourceURL: sourceURL,
                destinationDirectory: candidateDir,
                projectId: project.id,
                characterId: spec.primaryCharacterId,
                storyChapter: chapterTitle,
                tags: ["w3-candidate"]
            )

            let resolvedPath = asset?.filePath ?? sourceURL.path
            let resolvedSHA = asset?.currentSha256 ?? ((try? ImageIntegrityEngine.computeFileSHA256(url: sourceURL)) ?? "")
            let fp = asset == nil ? ImageIntegrityEngine.computePixelFingerprint(url: sourceURL) : nil
            let meta = asset == nil ? ImageIntegrityEngine.extractMetadata(from: sourceURL) : nil

            do {
                let candidate = try repository.addW3BeatCandidate(
                    projectId: project.id,
                    beatId: beat.id,
                    assetId: asset?.id,
                    filePath: resolvedPath,
                    originalFilename: sourceURL.lastPathComponent,
                    sha256: resolvedSHA,
                    dhash: asset?.dhash ?? fp?.dhash ?? 0,
                    width: asset?.width ?? fp?.width ?? 0,
                    height: asset?.height ?? fp?.height ?? 0,
                    fileSize: asset?.fileSize ?? fp?.fileSize ?? 0,
                    promptUsed: (asset?.prompt ?? meta?.prompt)?.isEmpty == false ? (asset?.prompt ?? meta?.prompt ?? assembledPromptText) : assembledPromptText,
                    modelName: asset?.modelName ?? meta?.modelName,
                    seed: asset?.seed ?? meta?.seed
                )
                created.append(candidate)
            } catch {
                vaultStore.showToast("Candidate import error: \(error.localizedDescription)")
            }
        }

        if let latest = created.last {
            vaultStore.reloadAll()
            selectedCandidateId = latest.id
            reload()
            vaultStore.showToast("Added \(created.count) candidate version\(created.count == 1 ? "" : "s") for '\(beat.title)'.")
        }
    }

    public func attachVaultAssetAsCandidate(_ asset: VaultAsset, for beat: StoryBeat) {
        guard let project = activeProject else { return }
        let assembledPromptText = assembledPrompt(for: beat).finalText
        do {
            let candidate = try repository.addW3BeatCandidate(
                projectId: project.id,
                beatId: beat.id,
                assetId: asset.id,
                filePath: asset.filePath,
                originalFilename: asset.filename,
                sha256: asset.currentSha256,
                dhash: asset.dhash,
                width: asset.width,
                height: asset.height,
                fileSize: asset.fileSize,
                promptUsed: (asset.prompt ?? "").isEmpty ? assembledPromptText : (asset.prompt ?? assembledPromptText),
                modelName: asset.modelName,
                seed: asset.seed
            )
            selectedCandidateId = candidate.id
            reload()
            vaultStore.showToast("Linked Vault image as v\(candidate.versionNumber) for '\(beat.title)'.")
        } catch {
            vaultStore.showToast("Link error: \(error.localizedDescription)")
        }
    }

    public func selectCandidateAsWinner(_ candidate: W3BeatCandidate) {
        guard let project = activeProject,
              let beat = vaultStore.storyBeats.first(where: { $0.id == candidate.beatId }) else { return }

        let chapterTitle = vaultStore.storyChapters.first(where: { $0.id == beat.chapterId })?.title
        let spec = beatSpec(for: beat)

        var resolvedAssetId = candidate.assetId
        if resolvedAssetId == nil || vaultStore.assetsById[resolvedAssetId ?? ""] == nil {
            let destDir = vaultStore.projectVaultDirectory(for: project)
                .appendingPathComponent("Workspace3", isDirectory: true)
                .appendingPathComponent("Promoted", isDirectory: true)
            try? FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
            if let asset = w2Store.importFileAsVaultAsset(
                sourceURL: candidate.fileURL,
                destinationDirectory: destDir,
                projectId: project.id,
                characterId: spec.primaryCharacterId,
                storyChapter: chapterTitle,
                tags: ["w3-candidate"]
            ) {
                resolvedAssetId = asset.id
            }
        }

        do {
            var resolvedPlacementId: String? = candidate.placementId
            if let assetId = resolvedAssetId {
                let existingPlacements = vaultStore.placements(forBeatId: beat.id)
                if let alreadyPlaced = existingPlacements.first(where: { $0.assetId == assetId }) {
                    resolvedPlacementId = alreadyPlaced.id
                } else if let prevWinner = selectedCandidate(forBeatId: beat.id),
                          let prevPid = prevWinner.placementId,
                          existingPlacements.contains(where: { $0.id == prevPid }) {
                    try repository.replacePlacementAsset(placementId: prevPid, newAssetId: assetId)
                    resolvedPlacementId = prevPid
                } else {
                    let placement = try repository.addPlacement(beatId: beat.id, assetId: assetId)
                    resolvedPlacementId = placement.id
                }
            }

            try repository.selectW3BeatCandidate(
                beatId: beat.id,
                candidateId: candidate.id,
                assetId: resolvedAssetId,
                placementId: resolvedPlacementId
            )

            vaultStore.reloadAll()
            selectedCandidateId = candidate.id
            reload()
            vaultStore.showToast("Selected v\(candidate.versionNumber) & placed into '\(beat.title)'.")
        } catch {
            vaultStore.showToast("Winner placement error: \(error.localizedDescription)")
        }
    }

    public func setCandidateRejection(_ candidate: W3BeatCandidate, isRejected: Bool, note: String) {
        do {
            try repository.setW3BeatCandidateRejection(
                candidateId: candidate.id,
                isRejected: isRejected,
                rejectionNote: note
            )
            reload()
            vaultStore.showToast(isRejected ? "Marked v\(candidate.versionNumber) rejected." : "Cleared rejection flag.")
        } catch {
            vaultStore.showToast("Reject update error: \(error.localizedDescription)")
        }
    }

    public func updateCandidateNotes(_ candidate: W3BeatCandidate, notes: String) {
        do {
            try repository.updateW3BeatCandidateNotes(candidateId: candidate.id, notes: notes)
            reload()
        } catch {
            vaultStore.showToast("Notes update error: \(error.localizedDescription)")
        }
    }

    public func promoteCandidateToCharacterReference(_ candidate: W3BeatCandidate) {
        guard let beat = vaultStore.storyBeats.first(where: { $0.id == candidate.beatId }) else { return }
        let spec = beatSpec(for: beat)
        let resolvedCharId = spec.primaryCharacterId
            ?? vaultStore.placements(forBeatId: beat.id).compactMap { vaultStore.assetsById[$0.assetId]?.characterId }.first
            ?? vaultStore.characters.first?.id

        guard let charId = resolvedCharId else {
            vaultStore.showToast("Assign a Primary Character to this beat first.")
            return
        }

        if let assetId = candidate.assetId, vaultStore.assetsById[assetId] != nil {
            w2Store.attachReferenceAsset(characterId: charId, assetId: assetId)
            return
        }

        guard let project = activeProject else { return }
        let refDir = vaultStore.projectVaultDirectory(for: project)
            .appendingPathComponent("Characters", isDirectory: true)
            .appendingPathComponent("promoted_refs", isDirectory: true)
        try? FileManager.default.createDirectory(at: refDir, withIntermediateDirectories: true)

        if let importedAsset = w2Store.importFileAsVaultAsset(
            sourceURL: candidate.fileURL,
            destinationDirectory: refDir,
            projectId: project.id,
            characterId: charId,
            storyChapter: nil,
            tags: ["reference-sheet", "w3-reference"]
        ) {
            vaultStore.reloadAll()
            w2Store.attachReferenceAsset(characterId: charId, assetId: importedAsset.id)
        } else {
            vaultStore.showToast("Could not read candidate image file to add reference.")
        }
    }

    public func openQuickLook(for candidate: W3BeatCandidate) {
        if let assetId = candidate.assetId, let existing = vaultStore.assetsById[assetId] {
            vaultStore.quickLookAsset = existing
            return
        }
        let ext = candidate.fileURL.pathExtension.isEmpty ? "png" : candidate.fileURL.pathExtension.lowercased()
        let specCharId = beatSpecsById[candidate.beatId]?.primaryCharacterId
        vaultStore.quickLookAsset = VaultAsset(
            id: candidate.id,
            shortId: String(candidate.id.prefix(4)).lowercased(),
            filename: candidate.fileURL.lastPathComponent,
            filePath: candidate.filePath,
            originalFilename: candidate.originalFilename,
            originalSha256: candidate.sha256,
            currentSha256: candidate.sha256,
            pixelHash: "\(candidate.width)x\(candidate.height):\(candidate.sha256.prefix(16))",
            dhash: candidate.dhash,
            width: candidate.width,
            height: candidate.height,
            fileSize: candidate.fileSize,
            fileExtension: ext,
            characterId: specCharId,
            projectId: candidate.projectId,
            prompt: candidate.promptUsed,
            modelName: candidate.modelName,
            seed: candidate.seed
        )
    }

    // MARK: - Publish Deadline & T-14 History Sync

    public func recordPublishDeadlineChange(previous: Date?, newDate: Date?, reason: String = "") {
        guard let project = activeProject else { return }
        var cfg = w2Store.projectConfig
        if cfg.projectId != project.id {
            cfg = (try? repository.fetchW2ProjectConfig(projectId: project.id)) ?? W2ProjectConfig(projectId: project.id)
        }
        let newISO = newDate.map { W2ProjectConfig.formatISODate(W2ProjectConfig.localCalendarDayStart(for: $0)) }
        let prevISO = previous.map { W2ProjectConfig.formatISODate(W2ProjectConfig.localCalendarDayStart(for: $0)) } ?? cfg.targetDeadline
        if cfg.targetDeadline == newISO && prevISO == newISO { return }

        var next = cfg
        next.targetDeadline = newISO
        next.tMinus14Date = W2ProjectConfig.computeTMinus14Date(from: newISO)
        let cleanReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = W2DeadlineHistoryEntry(
            previousDeadline: prevISO,
            newDeadline: newISO,
            reason: cleanReason.isEmpty ? (newISO == nil ? "Cleared Publish Date" : "Updated Publish Date") : cleanReason
        )
        next.deadlineHistory.insert(entry, at: 0)
        try? repository.upsertW2ProjectConfig(next)
        w2Store.reload()
        reload()
    }
}
