import Foundation
import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
public final class Workspace2Store: ObservableObject {
    public unowned let vaultStore: VaultStore
    public var repository: VaultRepository { vaultStore.repository }

    private static let supportedImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "tif", "tiff", "heic", "bmp"
    ]

    // MARK: - Published Workspace 2 State

    @Published public var projectConfig: W2ProjectConfig = W2ProjectConfig(projectId: "")
    @Published public var characterProfiles: [W2CharacterProfile] = []
    @Published public var sections: [W2Section] = []
    @Published public var chapters: [W2Chapter] = []
    @Published public var pages: [W2Page] = []
    @Published public var candidates: [W2PageCandidate] = []
    @Published public var qcIssues: [W2QCIssue] = []
    @Published public var checklists: [W2ChecklistItemState] = []
    @Published public var exports: [W2ExportRecord] = []

    // MARK: - Selection & UI State

    @Published public var selectedCharacterId: String? = nil
    @Published public var selectedSectionId: String? = nil
    @Published public var selectedChapterId: String? = nil
    @Published public var selectedPageId: String? = nil
    @Published public var selectedCandidateId: String? = nil
    @Published public var candidatesChapterFilterId: String? = nil
    @Published public var compareCandidateIds: [String] = []
    @Published public var isCompareMode: Bool = false

    private var cancellables: Set<AnyCancellable> = []
    private var lastLoadedProjectId: String? = nil
    private var isReloading: Bool = false

    // MARK: - Init

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
        bindVaultStore()
        reload()
    }

    private func bindVaultStore() {
        vaultStore.$selectedProjectId
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reload()
            }
            .store(in: &cancellables)

        vaultStore.$projects
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reload()
            }
            .store(in: &cancellables)

        vaultStore.$characters
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reload()
            }
            .store(in: &cancellables)
    }

    // MARK: - Fast Lookups

    public var activeProject: ComicProject? {
        vaultStore.selectedProject
    }

    public var characterProfilesById: [String: W2CharacterProfile] {
        Dictionary(uniqueKeysWithValues: characterProfiles.map { ($0.characterId, $0) })
    }

    public var pagesByChapterId: [String: [W2Page]] {
        Dictionary(grouping: pages, by: \.chapterId)
            .mapValues { list in
                list.sorted { lhs, rhs in
                    if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                    return lhs.pageNumber < rhs.pageNumber
                }
            }
    }

    public var candidatesByPageId: [String: [W2PageCandidate]] {
        Dictionary(grouping: candidates, by: \.pageId)
            .mapValues { list in
                list.sorted { lhs, rhs in
                    if lhs.versionNumber != rhs.versionNumber { return lhs.versionNumber > rhs.versionNumber }
                    return lhs.createdAt > rhs.createdAt
                }
            }
    }

    public var selectedCharacter: VaultCharacter? {
        if let cid = selectedCharacterId,
           let match = vaultStore.characters.first(where: { $0.id == cid }) {
            return match
        }
        return vaultStore.characters.first
    }

    public var selectedCharacterProfile: W2CharacterProfile? {
        guard let char = selectedCharacter else { return nil }
        return characterProfilesById[char.id] ?? W2CharacterProfile(characterId: char.id, projectId: activeProject?.id ?? "")
    }

    public var selectedSection: W2Section? {
        if let sid = selectedSectionId,
           let match = sections.first(where: { $0.id == sid }) {
            return match
        }
        return sections.first
    }

    public var selectedChapter: W2Chapter? {
        if let cid = selectedChapterId,
           let match = chapters.first(where: { $0.id == cid }) {
            return match
        }
        return chapters.first
    }

    public var selectedPage: W2Page? {
        if let pid = selectedPageId,
           let match = pages.first(where: { $0.id == pid }) {
            return match
        }
        if let chapter = selectedChapter {
            return pages(forChapterId: chapter.id).first
        }
        return pages.first
    }

    public var selectedCandidate: W2PageCandidate? {
        if let cid = selectedCandidateId,
           let match = candidates.first(where: { $0.id == cid }) {
            return match
        }
        if let page = selectedPage {
            return selectedCandidate(forPage: page) ?? candidates(forPageId: page.id).first
        }
        return nil
    }

    public var diagnosticsReport: W2DiagnosticsReport {
        Workspace2DiagnosticsEngine.buildReport(
            config: activeProject != nil ? projectConfig : nil,
            characters: vaultStore.characters,
            characterProfilesById: characterProfilesById,
            chapters: chapters,
            pagesByChapterId: pagesByChapterId,
            candidatesByPageId: candidatesByPageId,
            qcIssues: qcIssues
        )
    }

    public func chapters(forSectionId sectionId: String) -> [W2Chapter] {
        chapters.filter { $0.sectionId == sectionId }
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.chapterNumber < rhs.chapterNumber
            }
    }

    public func pages(forChapterId chapterId: String) -> [W2Page] {
        pagesByChapterId[chapterId] ?? []
    }

    public func candidates(forPageId pageId: String) -> [W2PageCandidate] {
        candidatesByPageId[pageId] ?? []
    }

    public func selectedCandidate(forPage page: W2Page) -> W2PageCandidate? {
        let list = candidates(forPageId: page.id)
        if let selectedId = page.selectedCandidateId,
           let exact = list.first(where: { $0.id == selectedId }) {
            return exact
        }
        return list.first(where: \.isSelected)
    }

    public func assembledPrompt(for page: W2Page) -> W2AssembledPrompt {
        let primaryChar = page.primaryCharacterId.flatMap { vaultStore.charactersById[$0] }
        let primaryProfile = page.primaryCharacterId.flatMap { characterProfilesById[$0] }
        let secondaryNames = page.secondaryCharacterIds.compactMap { vaultStore.charactersById[$0]?.name }
        return Workspace2PromptBuilder.build(
            page: page,
            projectConfig: projectConfig,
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
            projectConfig = W2ProjectConfig(projectId: "")
            characterProfiles = []
            sections = []
            chapters = []
            pages = []
            candidates = []
            qcIssues = []
            checklists = []
            exports = []
            selectedCharacterId = nil
            selectedSectionId = nil
            selectedChapterId = nil
            selectedPageId = nil
            selectedCandidateId = nil
            candidatesChapterFilterId = nil
            compareCandidateIds = []
            return
        }

        let projectChanged = (lastLoadedProjectId != project.id)
        lastLoadedProjectId = project.id
        if projectChanged {
            selectedSectionId = nil
            selectedChapterId = nil
            selectedPageId = nil
            selectedCandidateId = nil
            candidatesChapterFilterId = nil
            compareCandidateIds = []
            isCompareMode = false
        }

        do {
            projectConfig = try repository.fetchW2ProjectConfig(projectId: project.id)
            characterProfiles = try repository.fetchW2CharacterProfiles(projectId: project.id)
            sections = try repository.fetchW2Sections(projectId: project.id)
            chapters = try repository.fetchW2Chapters(projectId: project.id)
            pages = try repository.fetchW2Pages(projectId: project.id)
            candidates = try repository.fetchW2Candidates(projectId: project.id)
            qcIssues = try repository.fetchW2QCIssues(projectId: project.id)
            checklists = try repository.fetchW2Checklists(projectId: project.id)
            exports = try repository.fetchW2Exports(projectId: project.id)

            sanitizeSelections()
        } catch {
            vaultStore.showToast("Workspace 2 load error: \(error.localizedDescription)")
        }
    }

    private func sanitizeSelections() {
        if selectedCharacterId == nil || !vaultStore.characters.contains(where: { $0.id == selectedCharacterId }) {
            selectedCharacterId = vaultStore.characters.first?.id
        }
        if selectedSectionId == nil || !sections.contains(where: { $0.id == selectedSectionId }) {
            selectedSectionId = sections.first?.id
        }
        if selectedChapterId == nil || !chapters.contains(where: { $0.id == selectedChapterId }) {
            selectedChapterId = chapters.first?.id
        }
        if let cid = candidatesChapterFilterId, !chapters.contains(where: { $0.id == cid }) {
            candidatesChapterFilterId = nil
        }
        if let pid = selectedPageId {
            if !pages.contains(where: { $0.id == pid }) {
                selectedPageId = selectedChapter.flatMap { pages(forChapterId: $0.id).first?.id } ?? pages.first?.id
            }
        } else {
            selectedPageId = selectedChapter.flatMap { pages(forChapterId: $0.id).first?.id } ?? pages.first?.id
        }
        if let cid = selectedCandidateId, !candidates.contains(where: { $0.id == cid }) {
            selectedCandidateId = nil
        }
        if selectedCandidateId == nil, let page = selectedPage {
            selectedCandidateId = selectedCandidate(forPage: page)?.id ?? candidates(forPageId: page.id).first?.id
        }
        let validCandidateIds = Set(candidates.map(\.id))
        compareCandidateIds = compareCandidateIds.filter { validCandidateIds.contains($0) }
    }

    // MARK: - Project Config & Deadline

    public func updateProjectConfig(_ updated: W2ProjectConfig, deadlineChangeReason: String = "") {
        guard activeProject != nil else { return }
        var next = updated
        let previousDeadline = projectConfig.targetDeadline
        let newDeadline = updated.targetDeadline?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedNewDeadline = (newDeadline?.isEmpty == false) ? newDeadline : nil
        next.targetDeadline = normalizedNewDeadline
        next.tMinus14Date = W2ProjectConfig.computeTMinus14Date(from: normalizedNewDeadline)

        if previousDeadline != normalizedNewDeadline {
            let reasonTrimmed = deadlineChangeReason.trimmingCharacters(in: .whitespacesAndNewlines)
            let entry = W2DeadlineHistoryEntry(
                previousDeadline: previousDeadline,
                newDeadline: normalizedNewDeadline,
                reason: reasonTrimmed.isEmpty ? (previousDeadline == nil ? "Initial target deadline set" : "Updated target deadline") : reasonTrimmed
            )
            next.deadlineHistory.insert(entry, at: 0)
        }

        do {
            try repository.upsertW2ProjectConfig(next)
            reload()
            vaultStore.showToast("Saved Workspace 2 project configuration.")
        } catch {
            vaultStore.showToast("Config save error: \(error.localizedDescription)")
        }
    }

    // MARK: - Characters

    public func selectCharacter(_ characterId: String?) {
        selectedCharacterId = characterId
    }

    @discardableResult
    public func createCharacter(
        name: String,
        visualIdentitySummary: String = "",
        promptBaseline: String = "",
        promptConstraints: String = "",
        signatureProps: String = ""
    ) -> VaultCharacter? {
        guard let project = activeProject else { return nil }
        guard let created = vaultStore.createCharacter(name: name) else { return nil }
        let profile = W2CharacterProfile(
            characterId: created.id,
            projectId: project.id,
            visualIdentitySummary: visualIdentitySummary,
            promptBaseline: promptBaseline,
            promptConstraints: promptConstraints,
            approvedReferenceAssetIds: [],
            signatureProps: signatureProps
        )
        do {
            try repository.upsertW2CharacterProfile(profile)
            selectedCharacterId = created.id
            reload()
        } catch {
            vaultStore.showToast("Profile save error: \(error.localizedDescription)")
        }
        return created
    }

    public func saveCharacter(character: VaultCharacter, profile: W2CharacterProfile) {
        do {
            try repository.updateCharacter(character)
            try repository.upsertW2CharacterProfile(profile)
            vaultStore.reloadAll()
            reload()
            vaultStore.showToast("Saved character '\(character.name)'.")
        } catch {
            vaultStore.showToast("Save error: \(error.localizedDescription)")
        }
    }

    public func attachReferenceAsset(characterId: String, assetId: String) {
        guard let project = activeProject else { return }
        var profile = characterProfilesById[characterId] ?? W2CharacterProfile(characterId: characterId, projectId: project.id)
        if !profile.approvedReferenceAssetIds.contains(assetId) {
            profile.approvedReferenceAssetIds.append(assetId)
        }
        do {
            try repository.upsertW2CharacterProfile(profile)
            reload()
            vaultStore.showToast("Added reference sheet to character.")
        } catch {
            vaultStore.showToast("Reference save error: \(error.localizedDescription)")
        }
    }

    public func removeReferenceAsset(characterId: String, assetId: String) {
        guard let project = activeProject else { return }
        var profile = characterProfilesById[characterId] ?? W2CharacterProfile(characterId: characterId, projectId: project.id)
        profile.approvedReferenceAssetIds.removeAll { $0 == assetId }
        do {
            try repository.upsertW2CharacterProfile(profile)
            reload()
        } catch {
            vaultStore.showToast("Reference update error: \(error.localizedDescription)")
        }
    }

    public func openReferenceFilePicker(forCharacterId characterId: String) {
        let panel = NSOpenPanel()
        panel.title = "Import Approved Character Reference Sheets"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            importReferenceFiles(forCharacterId: characterId, urls: panel.urls)
        }
    }

    public func importReferenceFiles(forCharacterId characterId: String, urls: [URL]) {
        guard let project = activeProject else { return }
        let char = vaultStore.charactersById[characterId]
        let slug = char.map { ImageIntegrityEngine.slugify($0.name) }.flatMap { $0.isEmpty ? nil : $0 } ?? "character"
        let projectVaultDir = vaultStore.projectVaultDirectory(for: project)
        let refDir = projectVaultDir
            .appendingPathComponent("Characters", isDirectory: true)
            .appendingPathComponent(slug, isDirectory: true)
        try? FileManager.default.createDirectory(at: refDir, withIntermediateDirectories: true)

        var addedIds: [String] = []
        for url in Self.filterSupportedImageURLs(urls) {
            if let asset = importFileAsVaultAsset(
                sourceURL: url,
                destinationDirectory: refDir,
                projectId: project.id,
                characterId: characterId,
                storyChapter: nil,
                tags: ["reference-sheet", "w2-reference"]
            ) {
                addedIds.append(asset.id)
            }
        }

        if !addedIds.isEmpty {
            var profile = characterProfilesById[characterId] ?? W2CharacterProfile(characterId: characterId, projectId: project.id)
            for id in addedIds where !profile.approvedReferenceAssetIds.contains(id) {
                profile.approvedReferenceAssetIds.append(id)
            }
            try? repository.upsertW2CharacterProfile(profile)
            vaultStore.reloadAll()
            reload()
            vaultStore.showToast("Imported \(addedIds.count) reference sheet\(addedIds.count == 1 ? "" : "s").")
        }
    }

    // MARK: - Sections

    @discardableResult
    public func createSection(title: String, subtitle: String = "") -> W2Section? {
        guard let project = activeProject else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let section = try repository.createW2Section(projectId: project.id, title: trimmed, subtitle: subtitle)
            selectedSectionId = section.id
            reload()
            vaultStore.showToast("Created section '\(section.title)'.")
            return section
        } catch {
            vaultStore.showToast("Section error: \(error.localizedDescription)")
            return nil
        }
    }

    public func updateSection(_ section: W2Section) {
        do {
            try repository.updateW2Section(section)
            reload()
        } catch {
            vaultStore.showToast("Section save error: \(error.localizedDescription)")
        }
    }

    public func deleteSection(_ section: W2Section) {
        do {
            try repository.deleteW2Section(id: section.id)
            if selectedSectionId == section.id { selectedSectionId = nil }
            reload()
            vaultStore.showToast("Deleted section '\(section.title)'.")
        } catch {
            vaultStore.showToast("Delete error: \(error.localizedDescription)")
        }
    }

    // MARK: - Chapters

    @discardableResult
    public func createChapter(
        sectionId: String,
        title: String,
        targetPageCount: Int = 12,
        storySummary: String = "",
        scaffold: W2SpreadScaffold.Preset = .standard12Pages
    ) -> W2Chapter? {
        guard let project = activeProject else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let result = try repository.createW2Chapter(
                projectId: project.id,
                sectionId: sectionId,
                title: trimmed,
                targetPageCount: targetPageCount,
                storySummary: storySummary,
                scaffold: scaffold
            )
            selectedSectionId = sectionId
            selectedChapterId = result.chapter.id
            selectedPageId = result.pages.first?.id
            reload()
            let countNote = result.pages.isEmpty ? "empty" : "\(result.pages.count)p scaffold"
            vaultStore.showToast("Created chapter '\(result.chapter.title)' (\(countNote)).")
            return result.chapter
        } catch {
            vaultStore.showToast("Chapter error: \(error.localizedDescription)")
            return nil
        }
    }

    public func updateChapter(_ chapter: W2Chapter) {
        do {
            try repository.updateW2Chapter(chapter)
            reload()
        } catch {
            vaultStore.showToast("Chapter save error: \(error.localizedDescription)")
        }
    }

    public func deleteChapter(_ chapter: W2Chapter) {
        do {
            try repository.deleteW2Chapter(id: chapter.id)
            if selectedChapterId == chapter.id { selectedChapterId = nil }
            reload()
            vaultStore.showToast("Deleted chapter '\(chapter.title)'.")
        } catch {
            vaultStore.showToast("Delete error: \(error.localizedDescription)")
        }
    }

    public func selectChapter(_ chapterId: String?) {
        selectedChapterId = chapterId
        if let cid = chapterId {
            selectedPageId = pages(forChapterId: cid).first?.id
            if let firstPage = selectedPage {
                selectedCandidateId = selectedCandidate(forPage: firstPage)?.id ?? candidates(forPageId: firstPage.id).first?.id
            } else {
                selectedCandidateId = nil
            }
        }
    }

    // MARK: - Pages

    public func selectPage(_ pageId: String?) {
        selectedPageId = pageId
        if let pageId, let page = pages.first(where: { $0.id == pageId }) {
            selectedChapterId = page.chapterId
            selectedCandidateId = selectedCandidate(forPage: page)?.id ?? candidates(forPageId: page.id).first?.id
        } else {
            selectedCandidateId = nil
        }
        compareCandidateIds.removeAll()
        isCompareMode = false
    }

    @discardableResult
    public func createPage(chapterId: String) -> W2Page? {
        guard let project = activeProject else { return nil }
        do {
            let page = try repository.createW2Page(projectId: project.id, chapterId: chapterId)
            selectedChapterId = chapterId
            selectedPageId = page.id
            reload()
            vaultStore.showToast("Added Page \(page.pageNumber).")
            return page
        } catch {
            vaultStore.showToast("Page error: \(error.localizedDescription)")
            return nil
        }
    }

    public func updatePage(_ page: W2Page) {
        do {
            try repository.updateW2Page(page)
            reload()
        } catch {
            vaultStore.showToast("Page save error: \(error.localizedDescription)")
        }
    }

    public func deletePage(_ page: W2Page) {
        do {
            try repository.deleteW2Page(id: page.id)
            if selectedPageId == page.id { selectedPageId = nil }
            reload()
            vaultStore.showToast("Deleted Page \(page.pageNumber) and renumbered chapter.")
        } catch {
            vaultStore.showToast("Delete error: \(error.localizedDescription)")
        }
    }

    public func movePage(_ page: W2Page, delta: Int) {
        var chapterPages = pages(forChapterId: page.chapterId)
        guard let currentIndex = chapterPages.firstIndex(where: { $0.id == page.id }) else { return }
        let targetIndex = currentIndex + delta
        guard targetIndex >= 0, targetIndex < chapterPages.count else { return }
        chapterPages.swapAt(currentIndex, targetIndex)
        do {
            try repository.reorderW2Pages(chapterId: page.chapterId, orderedPageIds: chapterPages.map(\.id))
            selectedPageId = page.id
            reload()
        } catch {
            vaultStore.showToast("Reorder error: \(error.localizedDescription)")
        }
    }

    public func copyPromptToPasteboard(for page: W2Page) {
        let prompt = assembledPrompt(for: page)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt.finalText, forType: .string)
        vaultStore.showToast("Copied Page \(page.pageNumber) prompt to clipboard.")
    }

    // MARK: - Candidates (Non-Destructive Versioning)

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

    public func openCandidateFilePicker(forPageId pageId: String) {
        let panel = NSOpenPanel()
        panel.title = "Import Candidate Images for Page"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            importCandidateFiles(urls: panel.urls, forPageId: pageId)
        }
    }

    public func importCandidateFiles(urls: [URL], forPageId pageId: String) {
        guard let project = activeProject,
              let page = pages.first(where: { $0.id == pageId }) else { return }
        let validURLs = Self.filterSupportedImageURLs(urls)
        guard !validURLs.isEmpty else {
            vaultStore.showToast("No supported image files found.")
            return
        }

        let chapterTitle = chapters.first(where: { $0.id == page.chapterId })?.title ?? "chapter"
        let chapterSlug = ImageIntegrityEngine.slugify(chapterTitle)
        let projectVaultDir = vaultStore.projectVaultDirectory(for: project)
        let candidateDir = projectVaultDir
            .appendingPathComponent("Workspace2", isDirectory: true)
            .appendingPathComponent("Candidates", isDirectory: true)
            .appendingPathComponent(chapterSlug.isEmpty ? page.chapterId : chapterSlug, isDirectory: true)
            .appendingPathComponent(String(format: "p%02d", page.pageNumber), isDirectory: true)
        try? FileManager.default.createDirectory(at: candidateDir, withIntermediateDirectories: true)

        let assembledPromptText = assembledPrompt(for: page).finalText
        var importedCandidates: [W2PageCandidate] = []

        for sourceURL in validURLs {
            let asset = importFileAsVaultAsset(
                sourceURL: sourceURL,
                destinationDirectory: candidateDir,
                projectId: project.id,
                characterId: page.primaryCharacterId,
                storyChapter: chapterTitle,
                tags: ["w2-candidate", "p\(page.pageNumber)"]
            )

            let resolvedPath = asset?.filePath ?? sourceURL.path
            let resolvedSHA = asset?.currentSha256 ?? ((try? ImageIntegrityEngine.computeFileSHA256(url: sourceURL)) ?? "")
            let fp = asset == nil ? ImageIntegrityEngine.computePixelFingerprint(url: sourceURL) : nil
            let meta = asset == nil ? ImageIntegrityEngine.extractMetadata(from: sourceURL) : nil

            do {
                let candidate = try repository.addW2Candidate(
                    projectId: project.id,
                    pageId: page.id,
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
                importedCandidates.append(candidate)
            } catch {
                vaultStore.showToast("Candidate import error: \(error.localizedDescription)")
            }
        }

        if let latest = importedCandidates.last {
            vaultStore.reloadAll()
            selectedPageId = page.id
            selectedCandidateId = latest.id
            reload()
            vaultStore.showToast("Added \(importedCandidates.count) version\(importedCandidates.count == 1 ? "" : "s") for Page \(page.pageNumber).")
        }
    }

    public func attachVaultAssetAsCandidate(_ asset: VaultAsset, forPageId pageId: String) {
        guard let project = activeProject,
              let page = pages.first(where: { $0.id == pageId }) else { return }
        let assembledPromptText = assembledPrompt(for: page).finalText
        do {
            let candidate = try repository.addW2Candidate(
                projectId: project.id,
                pageId: page.id,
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
            selectedPageId = page.id
            selectedCandidateId = candidate.id
            reload()
            vaultStore.showToast("Linked Vault asset as v\(candidate.versionNumber) for Page \(page.pageNumber).")
        } catch {
            vaultStore.showToast("Link error: \(error.localizedDescription)")
        }
    }

    public func markCandidateAsSelected(_ candidate: W2PageCandidate) {
        do {
            try repository.selectW2Candidate(pageId: candidate.pageId, candidateId: candidate.id)
            selectedCandidateId = candidate.id
            reload()
            if let page = pages.first(where: { $0.id == candidate.pageId }) {
                vaultStore.showToast("Selected v\(candidate.versionNumber) as winner for Page \(page.pageNumber).")
            }
        } catch {
            vaultStore.showToast("Select error: \(error.localizedDescription)")
        }
    }

    public func setCandidateRejection(_ candidate: W2PageCandidate, isRejected: Bool, note: String) {
        do {
            try repository.setW2CandidateRejection(
                candidateId: candidate.id,
                isRejected: isRejected,
                rejectionNote: note
            )
            reload()
            vaultStore.showToast(isRejected ? "Marked v\(candidate.versionNumber) rejected." : "Cleared rejection flag.")
        } catch {
            vaultStore.showToast("Update error: \(error.localizedDescription)")
        }
    }

    public func updateCandidateNotes(_ candidate: W2PageCandidate, notes: String) {
        do {
            try repository.updateW2CandidateNotes(candidateId: candidate.id, notes: notes)
            reload()
        } catch {
            vaultStore.showToast("Note save error: \(error.localizedDescription)")
        }
    }

    public func promoteCandidateToCharacterReference(_ candidate: W2PageCandidate) {
        guard let page = pages.first(where: { $0.id == candidate.pageId }),
              let charId = page.primaryCharacterId else {
            vaultStore.showToast("Assign a Primary Character to this page first.")
            return
        }

        if let existingAssetId = candidate.assetId {
            attachReferenceAsset(characterId: charId, assetId: existingAssetId)
            return
        }

        guard let project = activeProject else { return }
        let srcURL = candidate.fileURL
        let refDir = vaultStore.projectVaultDirectory(for: project)
            .appendingPathComponent("Characters", isDirectory: true)
            .appendingPathComponent("promoted_refs", isDirectory: true)
        try? FileManager.default.createDirectory(at: refDir, withIntermediateDirectories: true)

        if let importedAsset = importFileAsVaultAsset(
            sourceURL: srcURL,
            destinationDirectory: refDir,
            projectId: project.id,
            characterId: charId,
            storyChapter: nil,
            tags: ["reference-sheet", "w2-reference"]
        ) {
            vaultStore.reloadAll()
            attachReferenceAsset(characterId: charId, assetId: importedAsset.id)
        } else {
            vaultStore.showToast("Could not read candidate image file to add reference.")
        }
    }

    public func openQuickLook(for candidate: W2PageCandidate) {
        if let assetId = candidate.assetId, let existing = vaultStore.assetsById[assetId] {
            vaultStore.quickLookAsset = existing
            return
        }
        let ext = candidate.fileURL.pathExtension.isEmpty ? "png" : candidate.fileURL.pathExtension.lowercased()
        let transientAsset = VaultAsset(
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
            characterId: pages.first(where: { $0.id == candidate.pageId })?.primaryCharacterId,
            projectId: candidate.projectId,
            prompt: candidate.promptUsed,
            modelName: candidate.modelName,
            seed: candidate.seed
        )
        vaultStore.quickLookAsset = transientAsset
    }

    // MARK: - Private Import Helpers

    static func filterSupportedImageURLs(_ urls: [URL]) -> [URL] {
        urls.filter { url in
            let ext = url.pathExtension.lowercased()
            return supportedImageExtensions.contains(ext) && FileManager.default.fileExists(atPath: url.path)
        }
    }

    func importFileAsVaultAsset(
        sourceURL: URL,
        destinationDirectory: URL,
        projectId: String,
        characterId: String?,
        storyChapter: String?,
        tags: [String]
    ) -> VaultAsset? {
        let fm = FileManager.default
        let destURL = VaultStore.uniqueDestinationURL(in: destinationDirectory, filename: sourceURL.lastPathComponent)
        do {
            try fm.copyItem(at: sourceURL, to: destURL)
            let sha = (try? ImageIntegrityEngine.computeFileSHA256(url: destURL)) ?? ""
            let fp = ImageIntegrityEngine.computePixelFingerprint(url: destURL)
            let meta = ImageIntegrityEngine.extractMetadata(from: destURL)
            let assetId = UUID().uuidString
            let shortId = String(assetId.prefix(4)).lowercased()
            let ext = destURL.pathExtension.isEmpty ? "png" : destURL.pathExtension.lowercased()

            let asset = VaultAsset(
                id: assetId,
                shortId: shortId,
                filename: destURL.lastPathComponent,
                filePath: destURL.path,
                originalFilename: sourceURL.lastPathComponent,
                originalSha256: sha,
                currentSha256: sha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                width: fp.width,
                height: fp.height,
                fileSize: fp.fileSize,
                fileExtension: ext,
                characterId: characterId,
                projectId: projectId,
                storyChapter: storyChapter,
                rating: 0,
                prompt: meta.prompt,
                negativePrompt: meta.negativePrompt,
                modelName: meta.modelName,
                seed: meta.seed,
                sourceTool: meta.sourceTool,
                tags: tags
            )
            try repository.insertAsset(asset)
            return asset
        } catch {
            return nil
        }
    }
}
