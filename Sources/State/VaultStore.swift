import Foundation
import SwiftUI
import AppKit

public enum PendingTemplateActionKind: Equatable, Sendable {
    case apply
    case replace
    case append
    case importFromDisk

    public var verbLabel: String {
        switch self {
        case .apply: return "Apply Template"
        case .replace: return "Replace Story"
        case .append: return "Append to Story"
        case .importFromDisk: return "Import JSON Template"
        }
    }
}

public enum ImportedTemplateApplyMode: Equatable, Sendable {
    case replace
    case append
    case saveOnly
}

public struct PendingTemplateValidationState: Identifiable {
    public let id = UUID()
    public let document: StoryTemplateDocument
    public let action: PendingTemplateActionKind
    public let report: StoryTemplateValidationReport

    public init(
        document: StoryTemplateDocument,
        action: PendingTemplateActionKind,
        report: StoryTemplateValidationReport
    ) {
        self.document = document
        self.action = action
        self.report = report
    }
}

public struct PendingImportedTemplateChoice: Identifiable {
    public let id = UUID()
    public let document: StoryTemplateDocument
    public let characterMapping: [String: String]
    public let resolvedTagMap: [String: String]

    public init(
        document: StoryTemplateDocument,
        characterMapping: [String: String],
        resolvedTagMap: [String: String]
    ) {
        self.document = document
        self.characterMapping = characterMapping
        self.resolvedTagMap = resolvedTagMap
    }
}

@MainActor
public final class VaultStore: ObservableObject {
    public let repository: VaultRepository

    // MARK: - Persistent Preferences

    private enum PrefKeys {
        static let managedVaultPath = "omnivaultx.managedVaultPath"
        static let importAction = "omnivaultx.importAction"
        static let rejectAction = "omnivaultx.rejectAction"
        static let autoRenameOnCommit = "omnivaultx.autoRenameOnCommit"
        static let autoEmbedMetadataOnCommit = "omnivaultx.autoEmbedMetadataOnCommit"
        static let selectedProjectId = "omnivaultx.selectedProjectId"
        static let affinityExportPath = "omnivaultx.affinityExportPath"
        static let externalEditorAppPath = "omnivaultx.externalEditorAppPath"
        static let databaseBackupFolderPath = "omnivaultx.databaseBackupFolderPath"
        static let autoBackupEnabled = "omnivaultx.autoBackupEnabled"
        static let storyAuditThresholds = "omnivaultx.storyAuditThresholds"
        static let vaultAuditThresholds = "omnivaultx.vaultAuditThresholds"
        static let storyBeatThumbnailSize = "omnivaultx.storyBeatThumbnailSize"
        static let storyDrawerThumbnailSize = "omnivaultx.storyDrawerThumbnailSize"
        static let characterQuotaStepIncrement = "omnivaultx.characterQuotaStepIncrement"
        static let selectedPublishICCProfilePath = "omnivaultx.selectedPublishICCProfilePath"
        static let customPublishICCProfilePaths = "omnivaultx.customPublishICCProfilePaths"
        static let copyImportedChapterPDFs = "omnivaultx.copyImportedChapterPDFs"
        static let publishPlannerSettings = "omnivaultx.publishPlannerSettings"
        static let includeSubfoldersOnImport = "omnivaultx.includeSubfoldersOnImport"
        static let autoRouteOmniVaultImagesToVault = "omnivaultx.autoRouteOmniVaultImagesToVault"
    }

    @Published public var managedVaultPath: String {
        didSet { UserDefaults.standard.set(managedVaultPath, forKey: PrefKeys.managedVaultPath) }
    }
    @Published public var affinityExportPath: String {
        didSet { UserDefaults.standard.set(affinityExportPath, forKey: PrefKeys.affinityExportPath) }
    }
    @Published public var externalEditorAppPath: String {
        didSet { UserDefaults.standard.set(externalEditorAppPath, forKey: PrefKeys.externalEditorAppPath) }
    }
    @Published public var databaseBackupFolderPath: String {
        didSet {
            UserDefaults.standard.set(databaseBackupFolderPath, forKey: PrefKeys.databaseBackupFolderPath)
            guard !isBootstrapping else { return }
            let clean = databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty && autoBackupEnabled {
                autoBackupEnabled = false
            } else {
                refreshBackupDatesFromDisk()
                startOrUpdateAutoBackupScheduler(runStartupHourlyNow: false)
            }
        }
    }
    @Published public var autoBackupEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoBackupEnabled, forKey: PrefKeys.autoBackupEnabled)
            guard !isBootstrapping else { return }
            if autoBackupEnabled && databaseBackupFolderPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                autoBackupEnabled = false
                showToast("Choose a backup folder first before enabling automatic backups.")
                return
            }
            startOrUpdateAutoBackupScheduler(runStartupHourlyNow: autoBackupEnabled)
        }
    }
    @Published public var importAction: TriageImportAction {
        didSet { UserDefaults.standard.set(importAction.rawValue, forKey: PrefKeys.importAction) }
    }
    @Published public var rejectAction: TriageRejectAction {
        didSet { UserDefaults.standard.set(rejectAction.rawValue, forKey: PrefKeys.rejectAction) }
    }
    @Published public var autoRenameOnCommit: Bool {
        didSet { UserDefaults.standard.set(autoRenameOnCommit, forKey: PrefKeys.autoRenameOnCommit) }
    }
    @Published public var autoEmbedMetadataOnCommit: Bool {
        didSet { UserDefaults.standard.set(autoEmbedMetadataOnCommit, forKey: PrefKeys.autoEmbedMetadataOnCommit) }
    }
    @Published public var includeSubfoldersOnImport: Bool = true {
        didSet {
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(includeSubfoldersOnImport, forKey: PrefKeys.includeSubfoldersOnImport)
        }
    }
    @Published public var autoRouteOmniVaultImagesToVault: Bool = true {
        didSet {
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(autoRouteOmniVaultImagesToVault, forKey: PrefKeys.autoRouteOmniVaultImagesToVault)
        }
    }
    @Published public var storyAuditThresholds: StoryAuditThresholds {
        didSet {
            if let encoded = try? JSONEncoder().encode(storyAuditThresholds) {
                UserDefaults.standard.set(encoded, forKey: PrefKeys.storyAuditThresholds)
            }
        }
    }
    @Published public var vaultAuditThresholds: VaultAuditThresholds {
        didSet {
            if let encoded = try? JSONEncoder().encode(vaultAuditThresholds) {
                UserDefaults.standard.set(encoded, forKey: PrefKeys.vaultAuditThresholds)
            }
        }
    }

    // MARK: - Persisted Domain Data

    @Published public var projects: [ComicProject] = []
    @Published public var projectAssetCounts: [String: Int] = [:]
    @Published public var selectedProjectId: String? {
        didSet {
            UserDefaults.standard.set(selectedProjectId, forKey: PrefKeys.selectedProjectId)
            if !isBootstrapping && !isReloadingAll && oldValue != selectedProjectId {
                resetWorkspaceStateForProjectSwitch()
                reloadAll()
            }
        }
    }
    @Published public var characters: [VaultCharacter] = [] {
        didSet {
            charactersById = Dictionary(characters.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        }
    }
    public private(set) var charactersById: [String: VaultCharacter] = [:]
    @Published public var selectedCharacterId: String? = nil
    @Published public var characterTagQuotas: [CharacterTagQuota] = []
    @Published public var characterOverviewActiveTab: CharacterOverviewMiniTab = .allQuotas
    @Published public var characterQuotaCountScope: CharacterQuotaCountScope = .allVault
    @Published public var characterQuotaLeadOnly: Bool = false
    @Published public var characterQuotaLayoutMode: CharacterQuotaLayoutMode = .matrix
    @Published public var characterQuotaMissingOnly: Bool = false
    @Published public var characterOverviewSelection: CharacterOverviewSelection? = nil
    @Published public var tags: [VaultTag] = []
    @Published public var assets: [VaultAsset] = [] {
        didSet {
            assetsById = Dictionary(assets.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        }
    }
    public private(set) var assetsById: [String: VaultAsset] = [:]

    // MARK: - Story & Affinity State

    @Published public var storyChapters: [StoryChapter] = []
    @Published public var storyBeats: [StoryBeat] = []
    @Published public var storyPlacements: [StoryPlacement] = []
    @Published public var storyScratchpadIdeas: [StoryScratchpadIdea] = []
    @Published public var storyBoardMode: StoryBoardViewMode = .board
    @Published public var isStoryScratchpadOpen: Bool = true
    @Published public var selectedChapterId: String? = nil
    @Published public var selectedBeatId: String? = nil
    @Published public var selectedPlacementId: String? = nil
    @Published public var isStoryVaultDrawerOpen: Bool = true
    @Published public var storyConflictQueue: [StoryPlacementConflict] = []
    @Published public var customTemplates: [StoryTemplateDocument] = []
    @Published public var isDroppingToBeat: Bool = false
    @Published public var storyOverviewSelection: StoryOverviewSelection? = nil
    @Published public var storyOverviewSortMode: StoryOverviewSortMode = .screenTime
    @Published public var storyOverviewShowUnusedCast: Bool = true
    @Published public var storyOverviewMode: StoryOverviewViewMode = .status
    @Published public var storyGapFilterMode: StoryGapFilterMode = .allGaps
    @Published public var storyMotifs: [StoryMotifRule] = []
    @Published public var dismissedAuditKeys: Set<String> = []
    @Published public var storyDoctorCategoryFilter: StoryAuditCategory? = nil
    @Published public var storyDoctorShowDismissed: Bool = false
    @Published public var storyPacingTagCategoryId: String = "camera"
    @Published public var storyBeatThumbnailSize: Double = 160.0 {
        didSet { UserDefaults.standard.set(storyBeatThumbnailSize, forKey: PrefKeys.storyBeatThumbnailSize) }
    }
    @Published public var storyDrawerThumbnailSize: Double = 96.0 {
        didSet { UserDefaults.standard.set(storyDrawerThumbnailSize, forKey: PrefKeys.storyDrawerThumbnailSize) }
    }
    @Published public var storyQuotas: [StoryQuota] = []
    @Published public var storyQuotaScopeFilter: StoryQuotaScopeFilter = .all
    @Published public var storyQuotaMissingOnly: Bool = false
    @Published public var storyQuotaSearchText: String = ""
    @Published public var selectedStoryQuotaId: String? = nil
    @Published public var blockedTemplateValidation: PendingTemplateValidationState? = nil
    @Published public var disambiguationTemplateValidation: PendingTemplateValidationState? = nil
    @Published public var pendingImportedTemplateChoice: PendingImportedTemplateChoice? = nil

    // MARK: - Database Backup & Restore State

    @Published public var lastHourlyBackupDate: Date? = nil
    @Published public var lastTenMinuteBackupDate: Date? = nil
    @Published public var lastBackupErrorMessage: String? = nil
    @Published public var isPerformingBackupOrRestore: Bool = false
    @Published public var pendingRestoreBackupURL: URL? = nil

    // MARK: - Finish, Publish & Quota Step State

    @Published public var selectedFinishPlacementId: String? = nil
    @Published public var finishFilterMode: FinishFilterMode = .all
    @Published public var finishFilterChapterId: String? = nil
    @Published public var characterQuotaStepIncrement: Int = 10 {
        didSet {
            let clamped = [1, 5, 10].contains(characterQuotaStepIncrement) ? characterQuotaStepIncrement : 10
            if characterQuotaStepIncrement != clamped {
                characterQuotaStepIncrement = clamped
                return
            }
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(clamped, forKey: PrefKeys.characterQuotaStepIncrement)
        }
    }
    @Published public var selectedPublishICCProfile: PublishICCProfileOption = .none {
        didSet {
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(selectedPublishICCProfile.filePath ?? "", forKey: PrefKeys.selectedPublishICCProfilePath)
        }
    }
    @Published public var customPublishICCProfiles: [PublishICCProfileOption] = [] {
        didSet {
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(customPublishICCProfiles.compactMap(\.filePath), forKey: PrefKeys.customPublishICCProfilePaths)
        }
    }
    @Published public var copyImportedChapterPDFs: Bool = false {
        didSet {
            guard !isBootstrapping else { return }
            UserDefaults.standard.set(copyImportedChapterPDFs, forKey: PrefKeys.copyImportedChapterPDFs)
        }
    }
    @Published public var thumbnailCacheStats: ThumbnailCache.CacheStats = .init(thumbnailCount: 0, fileCount: 0, totalBytes: 0)
    @Published public var databaseStorageStats: VaultRepository.DatabaseStorageStats = .init(mainBytes: 0, walBytes: 0, shmBytes: 0)
    @Published public var isOptimizingDatabase: Bool = false
    @Published public var publishMergeErrorMessage: String? = nil
    @Published public var lastPublishMergeResult: ChapterPDFMergeResult? = nil
    @Published public var isExportingPublish: Bool = false
    @Published public var publishPlannerSettings: PublishPlannerSettings = .default {
        didSet {
            guard !isBootstrapping else { return }
            if let encoded = try? JSONEncoder().encode(publishPlannerSettings) {
                UserDefaults.standard.set(encoded, forKey: PrefKeys.publishPlannerSettings)
            }
        }
    }
    @Published public var projectPublishPlan: ProjectPublishPlan = .defaultPlan(for: "")
    @Published public var publishExportHistory: [PublishExportRecord] = []
    @Published public var publishOverviewMode: PublishOverviewViewMode = .schedule
    @Published public var productionActivityLogs: [ProductionActivityEntry] = []

    private var isBootstrapping: Bool = true
    private var isReloadingAll: Bool = false

    // MARK: - Triage State

    @Published public var triageItems: [TriageItem] = []
    @Published public var selectedTriageIds: Set<String> = []
    @Published public var focusedTriageId: String? = nil
    @Published public var triagePresetCharacterId: String? = nil
    @Published public var triagePresetTags: Set<String> = []
    @Published public var triageFilter: String = "all" // all | undecided | keep | reject | duplicate
    @Published public var isImporting: Bool = false
    @Published public var importStatusText: String = ""
    @Published public var isCommitting: Bool = false
    @Published public var batchProgress: BatchProgressState? = nil
    private var activeBatchCancelFlag: AtomicCancelFlag? = nil
    private var activeBatchToken: UUID? = nil
    private var batchOverlayRevealTask: Task<Void, Never>? = nil

    // MARK: - Vault Filter, Overview & Selection State

    @Published public var searchQuery: String = ""
    @Published public var filterCharacterId: String? = nil // nil = all, "__none__" = unassigned, else char id
    @Published public var filterTags: Set<String> = []
    @Published public var filterStoryUsage: StoryUsageFilter = .all
    @Published public var filterQuickIssue: VaultQuickIssueFilter = .none
    @Published public var filterModelName: String? = nil
    @Published public var filterSourceTool: String? = nil
    @Published public var filterAssetIds: Set<String>? = nil
    @Published public var selectedAssetIds: Set<String> = []
    @Published public var focusedAssetId: String? = nil
    @Published public var thumbnailSize: Double = 180

    @Published public var vaultOverviewMode: VaultOverviewViewMode = .statusHealth
    @Published public var vaultOverviewSelection: VaultOverviewSelection? = nil
    @Published public var vaultDuplicateSensitivity: VaultDuplicateSensitivity = .balanced
    @Published public var vaultDuplicatesShowDismissed: Bool = false
    @Published public var vaultReserveSortMode: VaultReserveSortMode = .unusedAscending
    @Published public var dismissedDuplicateClusterKeys: Set<String> = []
    @Published public var hasAutoScannedVaultHealthForCurrentProject: Bool = false

    // MARK: - Overlays, Modals & Feedback

    @Published public var quickLookAsset: VaultAsset? = nil
    @Published public var renamingAsset: VaultAsset? = nil
    @Published public var trashConfirmAsset: VaultAsset? = nil
    @Published public var batchTrashConfirmAssets: [VaultAsset]? = nil
    @Published public var autoTagProposals: [AutoTagBatchProposal]? = nil
    @Published public var autoTagScannedCount: Int = 0
    @Published public var batchRenameAssetsTarget: [VaultAsset]? = nil
    @Published public var isVaultHealthModalOpen: Bool = false
    @Published public var vaultHealthReport: VaultHealthReport? = nil
    @Published public var isScanningVaultHealth: Bool = false
    @Published public var isRepairingMetadata: Bool = false
    @Published public var toastMessage: String? = nil
    @Published public var isRefreshingExternalChanges: Bool = false

    private var toastDismissTask: Task<Void, Never>? = nil
    var lastSeenVaultSignatures: [String: String] = [:]
    var isSyncingExternalChanges: Bool = false
    var lastExternalSyncTime: Date = .distantPast
    var autoBackupSchedulerTask: Task<Void, Never>? = nil
    var lastHourlyRunDate: Date = .distantPast
    var lastTenMinuteRunDate: Date = .distantPast

    public init(repository: VaultRepository? = nil) {
        if let repo = repository {
            self.repository = repo
        } else {
            do {
                self.repository = try VaultRepository()
            } catch {
                fatalError("Could not initialize OmniVaultX database: \(error)")
            }
        }

        let defaults = UserDefaults.standard
        let defaultVault = VaultRepository.defaultManagedVaultDirectory().path
        let defaultAffinity = AffinitySyncEngine.defaultAffinityExportDirectory().path
        self.managedVaultPath = defaults.string(forKey: PrefKeys.managedVaultPath) ?? defaultVault
        self.affinityExportPath = defaults.string(forKey: PrefKeys.affinityExportPath) ?? defaultAffinity
        self.externalEditorAppPath = defaults.string(forKey: PrefKeys.externalEditorAppPath) ?? ""
        let storedBackupFolder = (defaults.string(forKey: PrefKeys.databaseBackupFolderPath) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.databaseBackupFolderPath = storedBackupFolder
        let storedAutoBackup = defaults.object(forKey: PrefKeys.autoBackupEnabled) != nil
            ? defaults.bool(forKey: PrefKeys.autoBackupEnabled)
            : false
        self.autoBackupEnabled = !storedBackupFolder.isEmpty && storedAutoBackup
        self.importAction = TriageImportAction(rawValue: defaults.string(forKey: PrefKeys.importAction) ?? "") ?? .copy
        self.rejectAction = TriageRejectAction(rawValue: defaults.string(forKey: PrefKeys.rejectAction) ?? "") ?? .removeOnly

        if defaults.object(forKey: PrefKeys.autoRenameOnCommit) != nil {
            self.autoRenameOnCommit = defaults.bool(forKey: PrefKeys.autoRenameOnCommit)
        } else {
            self.autoRenameOnCommit = true
        }
        if defaults.object(forKey: PrefKeys.autoEmbedMetadataOnCommit) != nil {
            self.autoEmbedMetadataOnCommit = defaults.bool(forKey: PrefKeys.autoEmbedMetadataOnCommit)
        } else {
            self.autoEmbedMetadataOnCommit = true
        }
        if defaults.object(forKey: PrefKeys.includeSubfoldersOnImport) != nil {
            self.includeSubfoldersOnImport = defaults.bool(forKey: PrefKeys.includeSubfoldersOnImport)
        } else {
            self.includeSubfoldersOnImport = true
        }
        if defaults.object(forKey: PrefKeys.autoRouteOmniVaultImagesToVault) != nil {
            self.autoRouteOmniVaultImagesToVault = defaults.bool(forKey: PrefKeys.autoRouteOmniVaultImagesToVault)
        } else {
            self.autoRouteOmniVaultImagesToVault = true
        }
        if let threshData = defaults.data(forKey: PrefKeys.storyAuditThresholds),
           let decodedThresh = try? JSONDecoder().decode(StoryAuditThresholds.self, from: threshData) {
            self.storyAuditThresholds = decodedThresh
        } else {
            self.storyAuditThresholds = .default
        }
        if let vaultThreshData = defaults.data(forKey: PrefKeys.vaultAuditThresholds),
           let decodedVaultThresh = try? JSONDecoder().decode(VaultAuditThresholds.self, from: vaultThreshData) {
            self.vaultAuditThresholds = decodedVaultThresh
        } else {
            self.vaultAuditThresholds = .default
        }
        if defaults.object(forKey: PrefKeys.storyBeatThumbnailSize) != nil {
            let storedBeatSize = defaults.double(forKey: PrefKeys.storyBeatThumbnailSize)
            self.storyBeatThumbnailSize = min(380.0, max(90.0, storedBeatSize))
        } else {
            self.storyBeatThumbnailSize = 160.0
        }
        if defaults.object(forKey: PrefKeys.storyDrawerThumbnailSize) != nil {
            let storedDrawerSize = defaults.double(forKey: PrefKeys.storyDrawerThumbnailSize)
            self.storyDrawerThumbnailSize = min(140.0, max(72.0, storedDrawerSize))
        } else {
            self.storyDrawerThumbnailSize = 96.0
        }
        if defaults.object(forKey: PrefKeys.characterQuotaStepIncrement) != nil {
            let rawStep = defaults.integer(forKey: PrefKeys.characterQuotaStepIncrement)
            self.characterQuotaStepIncrement = [1, 5, 10].contains(rawStep) ? rawStep : 10
        } else {
            self.characterQuotaStepIncrement = 10
        }

        let savedCustomICCPaths = defaults.stringArray(forKey: PrefKeys.customPublishICCProfilePaths) ?? []
        var restoredCustomProfiles: [PublishICCProfileOption] = []
        var seenICCPaths: Set<String> = []
        for rawPath in savedCustomICCPaths {
            let stdPath = URL(fileURLWithPath: rawPath).standardizedFileURL.path
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: stdPath, isDirectory: &isDir), !isDir.boolValue else { continue }
            guard seenICCPaths.insert(stdPath).inserted else { continue }
            let name = (URL(fileURLWithPath: stdPath).lastPathComponent as NSString).deletingPathExtension
            restoredCustomProfiles.append(.profile(name: name, path: stdPath))
        }
        self.customPublishICCProfiles = restoredCustomProfiles

        let savedICCPath = (defaults.string(forKey: PrefKeys.selectedPublishICCProfilePath) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !savedICCPath.isEmpty,
           let matchedICC = (PublishICCProfileOption.discoverCMYKProfiles() + restoredCustomProfiles)
               .first(where: { $0.filePath == savedICCPath }) {
            self.selectedPublishICCProfile = matchedICC
        } else {
            self.selectedPublishICCProfile = .none
        }
        self.copyImportedChapterPDFs = defaults.bool(forKey: PrefKeys.copyImportedChapterPDFs)
        if let plannerData = defaults.data(forKey: PrefKeys.publishPlannerSettings),
           var decodedPlanner = try? JSONDecoder().decode(PublishPlannerSettings.self, from: plannerData) {
            decodedPlanner.sanitize()
            self.publishPlannerSettings = decodedPlanner
        } else {
            self.publishPlannerSettings = .default
        }

        self.selectedProjectId = defaults.string(forKey: PrefKeys.selectedProjectId)
        self.customTemplates = StoryTemplateCatalog.loadPersistedCustomTemplates()

        reloadAll()
        isBootstrapping = false
        refreshBackupDatesFromDisk()
        refreshStorageMaintenanceStats()
        startOrUpdateAutoBackupScheduler(runStartupHourlyNow: autoBackupEnabled)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.syncExternalFileChanges(silentIfNone: true, force: true)
        }
    }

    deinit {
        autoBackupSchedulerTask?.cancel()
    }

    // MARK: - Computed Helpers

    public var selectedProject: ComicProject? {
        if let pid = selectedProjectId, let match = projects.first(where: { $0.id == pid }) {
            return match
        }
        return projects.first
    }

    public func projectVaultDirectory(for project: ComicProject?) -> URL {
        let base = URL(fileURLWithPath: managedVaultPath, isDirectory: true)
        guard let project else { return base }
        return base.appendingPathComponent(project.folderSlug, isDirectory: true)
    }

    public var activeProjectVaultPath: String {
        projectVaultDirectory(for: selectedProject).path
    }

    public var selectedCharacter: VaultCharacter? {
        guard let cid = selectedCharacterId else { return nil }
        return charactersById[cid]
    }

    public struct TagGroup: Identifiable {
        public let category: TagCategoryDefinition
        public let tags: [VaultTag]
        public var id: String { category.id }
    }

    public var tagCategoryMap: [String: String] {
        Dictionary(
            tags.map { ($0.name.lowercased(), $0.category) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    public func categoryDisplayName(forTag tagName: String) -> String {
        if let cat = TagTaxonomy.category(forTagName: tagName) {
            return cat.displayName
        }
        if let stored = tags.first(where: { $0.name.caseInsensitiveCompare(tagName) == .orderedSame }),
           let cat = TagTaxonomy.category(forCategoryId: stored.category) {
            return cat.displayName
        }
        return "Custom & Production"
    }

    public func groupedTags(matching query: String = "") -> [TagGroup] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var buckets: [String: [VaultTag]] = [:]
        for tag in tags {
            let catId = TagTaxonomy.category(forCategoryId: tag.category)?.id ?? "custom"
            buckets[catId, default: []].append(tag)
        }

        return TagTaxonomy.categories.compactMap { cat in
            let canonicalOrder: [String: Int] = Dictionary(
                cat.tags.enumerated().map { ($0.element.lowercased(), $0.offset) },
                uniquingKeysWith: { first, _ in first }
            )
            let rawList = buckets[cat.id] ?? []
            let catMatches = !trimmed.isEmpty && cat.displayName.lowercased().contains(trimmed)
            let filtered = rawList.filter { tag in
                trimmed.isEmpty || catMatches || tag.name.lowercased().contains(trimmed)
            }
            guard !filtered.isEmpty else { return nil }

            let sorted = filtered.sorted { lhs, rhs in
                let li = canonicalOrder[lhs.name.lowercased()]
                let ri = canonicalOrder[rhs.name.lowercased()]
                switch (li, ri) {
                case let (a?, b?): return a < b
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
            }
            return TagGroup(category: cat, tags: sorted)
        }
    }

    public func matchingTags(query: String, limit: Int = 14) -> [VaultTag] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return [] }
        let prefixHits = tags.filter { $0.name.lowercased().hasPrefix(trimmed) }
        let containsHits = tags.filter { !$0.name.lowercased().hasPrefix(trimmed) && $0.name.lowercased().contains(trimmed) }
        return Array((prefixHits + containsHits).prefix(limit))
    }

    public var triagePendingCount: Int {
        triageItems.filter { $0.decision == .undecided }.count
    }

    public var triageKeepCount: Int {
        triageItems.filter { $0.decision == .keep && !$0.isDuplicate }.count
    }

    public var triageRejectCount: Int {
        triageItems.filter { $0.decision == .reject }.count
    }

    public var triageDuplicateCount: Int {
        triageItems.filter { $0.isDuplicate }.count
    }

    public var filteredTriageItems: [TriageItem] {
        switch triageFilter {
        case "undecided": return triageItems.filter { $0.decision == .undecided }
        case "keep": return triageItems.filter { $0.decision == .keep }
        case "reject": return triageItems.filter { $0.decision == .reject }
        case "duplicate": return triageItems.filter { $0.isDuplicate }
        default: return triageItems
        }
    }

    public var focusedTriageItem: TriageItem? {
        if let fid = focusedTriageId, let match = triageItems.first(where: { $0.id == fid }) {
            return match
        }
        return filteredTriageItems.first ?? triageItems.first
    }

    public var focusedVaultAsset: VaultAsset? {
        if let fid = focusedAssetId, let match = assetsById[fid] {
            return match
        }
        if let firstSelected = selectedAssetIds.first, let match = assetsById[firstSelected] {
            return match
        }
        return nil
    }

    public var unassignedAssetCount: Int {
        assets.filter { !$0.hasAnyCharacter }.count
    }

    public func characterName(for characterId: String?) -> String? {
        guard let cid = characterId else { return nil }
        return charactersById[cid]?.name
    }

    public func assetCount(forCharacterId cid: String) -> Int {
        assets.filter { $0.containsCharacter(cid) }.count
    }

    public func assetCount(forTag tagName: String) -> Int {
        assets.filter { asset in
            asset.tags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
        }.count
    }

    public var hasActiveVaultFilters: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || filterCharacterId != nil
            || !filterTags.isEmpty
            || filterStoryUsage != .all
            || filterQuickIssue != .none
            || filterModelName != nil
            || filterSourceTool != nil
            || filterAssetIds != nil
    }

    public var filteredAssets: [VaultAsset] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let missingIds: Set<String> = filterQuickIssue == .missingFile
            ? Set((vaultHealthReport?.missingFileAssets ?? []).map(\.id))
            : []
        let outOfSyncIds: Set<String> = filterQuickIssue == .metadataOutOfSync
            ? Set((vaultHealthReport?.metadataOutOfSyncAssets ?? []).map(\.id))
            : []

        return assets.filter { asset in
            if let assetIdSubset = filterAssetIds, !assetIdSubset.contains(asset.id) {
                return false
            }

            if let charFilter = filterCharacterId {
                if charFilter == "__none__" {
                    if asset.hasAnyCharacter { return false }
                } else if !asset.containsCharacter(charFilter) {
                    return false
                }
            }

            if !filterTags.isEmpty {
                let assetTagSet = Set(asset.tags.map { $0.lowercased() })
                for requiredTag in filterTags {
                    if !assetTagSet.contains(requiredTag.lowercased()) {
                        return false
                    }
                }
            }

            if let modelFilter = filterModelName {
                let cleaned = (asset.modelName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if modelFilter == "__unknown__" {
                    if !cleaned.isEmpty { return false }
                } else if cleaned.caseInsensitiveCompare(modelFilter) != .orderedSame {
                    return false
                }
            }

            if let toolFilter = filterSourceTool {
                let cleaned = asset.sourceTool.trimmingCharacters(in: .whitespacesAndNewlines)
                let resolved = cleaned.isEmpty ? "Manual" : cleaned
                if resolved.caseInsensitiveCompare(toolFilter) != .orderedSame {
                    return false
                }
            }

            switch filterStoryUsage {
            case .all:
                break
            case .unassigned:
                if asset.isInStory { return false }
            case .inStory:
                if !asset.isInStory { return false }
            }

            switch filterQuickIssue {
            case .none:
                break
            case .untagged:
                if !asset.tags.isEmpty { return false }
            case .noPrompt:
                if let p = asset.prompt, !p.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return false
                }
            case .underTagged:
                if !vaultAuditThresholds.isUnderTagged(asset) { return false }
            case .lowResolution:
                if !vaultAuditThresholds.isLowResolution(asset) { return false }
            case .aspectOutlier:
                if !vaultAuditThresholds.isAspectOutlier(asset) { return false }
            case .missingFile:
                if !missingIds.contains(asset.id) { return false }
            case .metadataOutOfSync:
                if !outOfSyncIds.contains(asset.id) { return false }
            case .unusedGems:
                if !VaultOverviewEngine.isUnusedGem(asset, thresholds: vaultAuditThresholds) { return false }
            }

            if !query.isEmpty {
                let charName = characterName(for: asset.characterId)?.lowercased() ?? ""
                let coStarMatch = asset.secondaryCharacterIds.contains { secId in
                    (characterName(for: secId)?.lowercased() ?? "").contains(query)
                }
                let matchesFilename = asset.filename.lowercased().contains(query)
                let matchesOrig = asset.originalFilename.lowercased().contains(query)
                let matchesChar = charName.contains(query) || coStarMatch
                let matchesTag = asset.tags.contains { $0.lowercased().contains(query) }
                let matchesPrompt = (asset.prompt ?? "").lowercased().contains(query)
                if !(matchesFilename || matchesOrig || matchesChar || matchesTag || matchesPrompt) {
                    return false
                }
            }

            return true
        }
    }

    public func assets(for character: VaultCharacter) -> [VaultAsset] {
        assets.filter { $0.containsCharacter(character.id) }
    }

    // MARK: - Reloading & Project Isolation Reset

    func resetWorkspaceStateForProjectSwitch() {
        selectedChapterId = nil
        selectedBeatId = nil
        selectedPlacementId = nil
        selectedFinishPlacementId = nil
        finishFilterChapterId = nil
        finishFilterMode = .all
        selectedCharacterId = nil
        characterTagQuotas.removeAll()
        characterOverviewActiveTab = .allQuotas
        characterOverviewSelection = nil

        searchQuery = ""
        filterCharacterId = nil
        filterTags.removeAll()
        filterStoryUsage = .all
        filterQuickIssue = .none
        filterModelName = nil
        filterSourceTool = nil
        filterAssetIds = nil
        selectedAssetIds.removeAll()
        focusedAssetId = nil
        vaultOverviewSelection = nil
        dismissedDuplicateClusterKeys.removeAll()
        hasAutoScannedVaultHealthForCurrentProject = false

        triageItems.removeAll()
        selectedTriageIds.removeAll()
        focusedTriageId = nil
        triagePresetCharacterId = nil
        triagePresetTags.removeAll()
        triageFilter = "all"

        storyConflictQueue.removeAll()
        storyScratchpadIdeas.removeAll()
        storyOverviewSelection = nil
        storyDoctorCategoryFilter = nil
        storyQuotas.removeAll()
        selectedStoryQuotaId = nil
        storyQuotaSearchText = ""
        blockedTemplateValidation = nil
        disambiguationTemplateValidation = nil
        pendingImportedTemplateChoice = nil
        quickLookAsset = nil
        renamingAsset = nil
        trashConfirmAsset = nil
        batchTrashConfirmAssets = nil
        autoTagProposals = nil
        batchRenameAssetsTarget = nil
        vaultHealthReport = nil
        publishMergeErrorMessage = nil
        lastPublishMergeResult = nil
        projectPublishPlan = .defaultPlan(for: selectedProjectId ?? "")
        publishExportHistory.removeAll()
        productionActivityLogs.removeAll()
        lastSeenVaultSignatures.removeAll()
    }

    public func reloadAll() {
        isReloadingAll = true
        defer { isReloadingAll = false }

        do {
            projects = try repository.fetchProjects()
            if selectedProjectId == nil || !projects.contains(where: { $0.id == selectedProjectId }) {
                selectedProjectId = projects.first?.id
            }
            projectAssetCounts = (try? repository.fetchProjectAssetCounts()) ?? [:]

            let activeProjectId = selectedProject?.id
            characters = try repository.fetchCharacters(projectId: activeProjectId)
            if selectedCharacterId == nil || !characters.contains(where: { $0.id == selectedCharacterId }) {
                selectedCharacterId = characters.first?.id
            }
            tags = try repository.fetchTags()
            assets = try repository.fetchAssets(projectId: activeProjectId)
            if let activeProjectId {
                dismissedDuplicateClusterKeys = (try? repository.fetchDismissedDuplicateClusterKeys(projectId: activeProjectId)) ?? []
                characterTagQuotas = (try? repository.fetchCharacterTagQuotas(projectId: activeProjectId)) ?? []
            } else {
                dismissedDuplicateClusterKeys = []
                characterTagQuotas = []
            }
            sanitizeCharacterOverviewSelection()
            reloadStory()
        } catch {
            showToast("Database error: \(error.localizedDescription)")
        }
    }

    public func reloadStory() {
        guard let projectId = selectedProject?.id else {
            storyChapters = []
            storyBeats = []
            storyPlacements = []
            storyScratchpadIdeas = []
            storyMotifs = []
            storyQuotas = []
            dismissedAuditKeys = []
            projectPublishPlan = .defaultPlan(for: "")
            publishExportHistory = []
            productionActivityLogs = []
            selectedChapterId = nil
            selectedBeatId = nil
            selectedPlacementId = nil
            selectedStoryQuotaId = nil
            return
        }
        do {
            storyChapters = try repository.fetchChapters(projectId: projectId)
            storyBeats = try repository.fetchBeats(projectId: projectId)
            storyPlacements = try repository.fetchPlacements(projectId: projectId)
            storyScratchpadIdeas = (try? repository.fetchScratchpadIdeas(projectId: projectId)) ?? []
            storyMotifs = (try? repository.fetchStoryMotifs(projectId: projectId)) ?? []
            storyQuotas = (try? repository.fetchStoryQuotas(projectId: projectId)) ?? []
            dismissedAuditKeys = (try? repository.fetchDismissedAuditKeys(projectId: projectId)) ?? []
            projectPublishPlan = (try? repository.fetchProjectPublishPlan(projectId: projectId)) ?? .defaultPlan(for: projectId)
            publishExportHistory = (try? repository.fetchPublishExportHistory(projectId: projectId)) ?? []
            let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            let sinceKey = PublishPlannerEngine.dayKey(for: thirtyDaysAgo)
            productionActivityLogs = (try? repository.fetchProductionActivityLogs(projectId: projectId, sinceDayKey: sinceKey)) ?? []

            if selectedChapterId == nil || !storyChapters.contains(where: { $0.id == selectedChapterId }) {
                selectedChapterId = storyChapters.first?.id
            }
            if let beatId = selectedBeatId,
               let existingBeat = storyBeats.first(where: { $0.id == beatId }) {
                selectedChapterId = existingBeat.chapterId
            } else if let cid = selectedChapterId {
                selectedBeatId = storyBeats.first(where: { $0.chapterId == cid })?.id
            } else {
                selectedBeatId = storyBeats.first?.id
            }
            if let pid = selectedPlacementId, !storyPlacements.contains(where: { $0.id == pid }) {
                selectedPlacementId = nil
            }
            if let qid = selectedStoryQuotaId, !storyQuotas.contains(where: { $0.id == qid }) {
                selectedStoryQuotaId = nil
            }
            sanitizeStoryOverviewSelection()
        } catch {
            showToast("Story error: \(error.localizedDescription)")
        }
    }

    private func sanitizeStoryOverviewSelection() {
        guard let sel = storyOverviewSelection else { return }
        switch sel {
        case .character(let cid, let chId):
            guard characters.contains(where: { $0.id == cid }) else {
                storyOverviewSelection = nil
                return
            }
            if let chId, !storyChapters.contains(where: { $0.id == chId }) {
                storyOverviewSelection = .character(characterId: cid, chapterId: nil)
            }
        case .unassigned(let chId):
            if let chId, !storyChapters.contains(where: { $0.id == chId }) {
                storyOverviewSelection = .unassigned(chapterId: nil)
            }
        case .pairing(let aId, let bId):
            let charSet = Set(characters.map(\.id))
            if !charSet.contains(aId) || !charSet.contains(bId) {
                storyOverviewSelection = nil
            }
        case .motif(let motifId, let chId):
            guard storyMotifs.contains(where: { $0.id == motifId }) else {
                storyOverviewSelection = nil
                return
            }
            if let chId, !storyChapters.contains(where: { $0.id == chId }) {
                storyOverviewSelection = .motif(motifId: motifId, chapterId: nil)
            }
        }
    }

    // MARK: - Toast

    public func showToast(_ message: String) {
        toastDismissTask?.cancel()
        toastMessage = message
        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    // MARK: - Triage Ingestion

    public func openFilePickerForTriage() {
        let panel = NSOpenPanel()
        panel.title = "Import Images or Folders into Triage"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .folder]

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            ingestToTriage(urls: panel.urls)
        }
    }

    // MARK: - Batch Progress & Cancellation Helpers

    @discardableResult
    private func beginBatchProgress(
        kind: BatchOperationKind,
        title: String? = nil,
        initialPhase: String,
        initialTotal: Int = 0
    ) -> (token: UUID, cancelFlag: AtomicCancelFlag) {
        batchOverlayRevealTask?.cancel()
        batchOverlayRevealTask = nil

        let token = UUID()
        let cancelFlag = AtomicCancelFlag()
        let immediate = initialTotal >= 10

        activeBatchToken = token
        activeBatchCancelFlag = cancelFlag
        batchProgress = BatchProgressState(
            kind: kind,
            title: title ?? kind.defaultTitle,
            phaseText: initialPhase,
            currentFilename: "",
            processedCount: 0,
            totalCount: initialTotal,
            folderCount: 0,
            startedAt: Date(),
            isOverlayVisible: immediate,
            isCancelling: false,
            statPills: []
        )

        if !immediate {
            batchOverlayRevealTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled,
                      let self,
                      self.activeBatchToken == token,
                      self.batchProgress != nil else { return }
                self.batchProgress?.isOverlayVisible = true
            }
        }

        return (token, cancelFlag)
    }

    public func cancelActiveBatchOperation() {
        guard let flag = activeBatchCancelFlag else { return }
        flag.cancel()
        if batchProgress != nil {
            batchProgress?.isCancelling = true
            batchProgress?.phaseText = "Cancelling safely after current file…"
        }
    }

    private func endBatchProgress(for token: UUID) {
        guard activeBatchToken == token else { return }
        batchOverlayRevealTask?.cancel()
        batchOverlayRevealTask = nil
        activeBatchToken = nil
        activeBatchCancelFlag = nil
        batchProgress = nil
    }

    public func ingestToTriage(urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard activeBatchToken == nil, !isImporting, !isCommitting, !isDroppingToBeat else {
            showToast("Another batch operation is already running.")
            return
        }

        isImporting = true
        importStatusText = "Scanning images…"
        let (batchToken, cancelFlag) = beginBatchProgress(
            kind: .triageImport,
            title: "Importing to Triage",
            initialPhase: includeSubfoldersOnImport ? "Scanning folders & subfolders…" : "Scanning selected files & folders…",
            initialTotal: 0
        )

        let existingQueuePaths = Set(triageItems.map { $0.sourceURL.standardizedFileURL.path })
        let existingQueueShas = Set(triageItems.map(\.originalSha256).filter { !$0.isEmpty })
        let existingQueuePixels = Set(triageItems.map(\.pixelHash).filter { BatchImportEngine.isValidPixelHash($0) })
        let includeSubfolders = includeSubfoldersOnImport
        let autoRouteOmni = autoRouteOmniVaultImagesToVault
        let moveSource = (importAction == .move)
        let vaultRoot = projectVaultDirectory(for: selectedProject)
        let projectId = selectedProject?.id
        let repo = repository
        let presetCharId = triagePresetCharacterId
        let presetTags = triagePresetTags
        let vaultIndex = VaultAssetHashIndex(assets: assets)
        let charList = characters
        let tagList = tags
        let catMap = tagCategoryMap
        let publishImportProgress: @Sendable (BatchImportProgressUpdate, String) -> Void = { [weak self] update, foldersText in
            Task { @MainActor in
                guard let self, self.activeBatchToken == batchToken else { return }
                let cancelling = self.batchProgress?.isCancelling == true
                self.batchProgress?.processedCount = update.processed
                self.batchProgress?.totalCount = update.total
                self.batchProgress?.currentFilename = update.currentFilename
                self.batchProgress?.phaseText = cancelling
                    ? "Cancelling safely (\(update.processed) / \(update.total))…"
                    : "Analyzing \(update.processed) / \(update.total) across \(foldersText)"
                var pills: [BatchProgressStat] = [
                    BatchProgressStat(id: "vault_dups", label: "Vault Dups", value: "\(update.vaultDuplicates)", tone: update.vaultDuplicates > 0 ? .warning : .neutral),
                    BatchProgressStat(id: "inbatch_skip", label: "In-Batch Skipped", value: "\(update.inBatchSkipped)", tone: update.inBatchSkipped > 0 ? .accent : .neutral),
                    BatchProgressStat(id: "auto_tagged", label: "Auto-Tagged", value: "\(update.autoTagged)", tone: update.autoTagged > 0 ? .success : .neutral)
                ]
                if autoRouteOmni && update.autoRoutableOmniVault > 0 {
                    pills.append(
                        BatchProgressStat(id: "auto_vault", label: "Auto-Vault", value: "\(update.autoRoutableOmniVault)", tone: .success)
                    )
                }
                self.batchProgress?.statPills = pills
                self.importStatusText = "Analyzing \(update.processed) / \(update.total)…"
            }
        }
        let publishAutoVaultProgress: @Sendable (Int, Int, String) -> Void = { [weak self] processed, routeTotal, filename in
            Task { @MainActor in
                guard let self, self.activeBatchToken == batchToken else { return }
                self.batchProgress?.processedCount = processed
                self.batchProgress?.totalCount = max(1, routeTotal)
                self.batchProgress?.currentFilename = filename
                self.batchProgress?.phaseText = "Auto-Vault \(processed) / \(routeTotal)…"
            }
        }

        Task {
            let discovery: FolderDiscoveryResult = await Task.detached(priority: .userInitiated) {
                BatchImportEngine.collectImageURLs(
                    from: urls,
                    excludingPaths: existingQueuePaths,
                    includeSubfolders: includeSubfolders
                )
            }.value

            if cancelFlag.isCancelled {
                isImporting = false
                importStatusText = ""
                endBatchProgress(for: batchToken)
                showToast("Import cancelled before analysis started.")
                return
            }

            if discovery.urls.isEmpty {
                isImporting = false
                importStatusText = ""
                endBatchProgress(for: batchToken)
                showToast("No new PNG/JPG/WebP images found.")
                return
            }

            let total = discovery.urls.count
            let foldersText = "\(discovery.folderCount) folder\(discovery.folderCount == 1 ? "" : "s")"
            importStatusText = "Analyzing \(total) image(s)…"

            if activeBatchToken == batchToken {
                batchProgress?.totalCount = total
                batchProgress?.folderCount = discovery.folderCount
                batchProgress?.phaseText = "Found \(total) image\(total == 1 ? "" : "s") across \(foldersText)"
                if total >= 10 {
                    batchOverlayRevealTask?.cancel()
                    batchOverlayRevealTask = nil
                    batchProgress?.isOverlayVisible = true
                }
            }

            let analysisResult = await BatchImportEngine.analyzeTriageBatch(
                urls: discovery.urls,
                vaultIndex: vaultIndex,
                existingQueueShas: existingQueueShas,
                existingQueuePixelHashes: existingQueuePixels,
                presetCharacterId: presetCharId,
                presetTags: presetTags,
                availableTags: tagList,
                characters: charList,
                tagCategoryMap: catMap,
                autoRouteOmniVaultToVault: autoRouteOmni,
                cancelFlag: cancelFlag
            ) { update in
                publishImportProgress(update, foldersText)
            }

            let skippedCount = analysisResult.inBatchSkippedCount

            if autoRouteOmni && analysisResult.items.contains(where: { $0.embeddedMeta != nil }) {
                if activeBatchToken == batchToken {
                    batchProgress?.phaseText = "Auto-importing OmniVaultX images directly to Vault…"
                }

                let autoResult = await Task.detached(priority: .userInitiated) {
                    BatchImportEngine.commitAutoRoutedOmniVaultItems(
                        items: analysisResult.items,
                        repository: repo,
                        projectId: projectId,
                        vaultRoot: vaultRoot,
                        existingCharacters: charList,
                        moveSource: moveSource,
                        cancelFlag: cancelFlag,
                        onProgress: publishAutoVaultProgress
                    )
                }.value

                let remaining = autoResult.remainingTriageItems
                triageItems.append(contentsOf: remaining)
                if focusedTriageId == nil {
                    focusedTriageId = remaining.first?.id
                }
                if selectedTriageIds.isEmpty, let first = remaining.first {
                    selectedTriageIds = [first.id]
                }

                if !autoResult.importedAssets.isEmpty || !autoResult.createdCharacters.isEmpty {
                    reloadAll()
                }

                isImporting = false
                importStatusText = ""
                endBatchProgress(for: batchToken)

                var parts: [String] = []
                let importedCount = autoResult.importedAssets.count
                if importedCount > 0 {
                    var msg = "\(importedCount) OmniVaultX image\(importedCount == 1 ? "" : "s") auto-imported to Vault"
                    if !autoResult.createdCharacters.isEmpty {
                        msg += " (+\(autoResult.createdCharacters.count) char)"
                    }
                    parts.append(msg)
                }
                if !remaining.isEmpty {
                    parts.append("\(remaining.count) new image\(remaining.count == 1 ? "" : "s") in Triage")
                }
                if autoResult.skippedOmniDuplicates > 0 {
                    parts.append("\(autoResult.skippedOmniDuplicates) OmniVaultX dup\(autoResult.skippedOmniDuplicates == 1 ? "" : "s") skipped")
                }
                let remainingVaultDups = remaining.filter(\.isDuplicate).count
                if remainingVaultDups > 0 {
                    parts.append("\(remainingVaultDups) already in Vault")
                }
                if skippedCount > 0 {
                    parts.append("\(skippedCount) exact dup\(skippedCount == 1 ? "" : "s") skipped")
                }
                let remainingAutoTagged = remaining.filter(\.hasAutoDetections).count
                if remainingAutoTagged > 0 {
                    parts.append("\(remainingAutoTagged) auto-tagged")
                }
                if autoResult.failedCount > 0 {
                    parts.append("\(autoResult.failedCount) failed")
                }
                if parts.isEmpty {
                    parts.append("No new images imported")
                }
                showToast(parts.joined(separator: " · "))
                return
            }

            triageItems.append(contentsOf: analysisResult.items)
            if focusedTriageId == nil {
                focusedTriageId = analysisResult.items.first?.id
            }
            if selectedTriageIds.isEmpty, let first = analysisResult.items.first {
                selectedTriageIds = [first.id]
            }

            isImporting = false
            importStatusText = ""
            endBatchProgress(for: batchToken)

            let loaded = analysisResult.items.count
            let dupCount = analysisResult.vaultDuplicateCount
            let autoCount = analysisResult.autoTaggedCount

            var parts: [String] = []
            if analysisResult.wasCancelled {
                parts.append("Cancelled — kept \(loaded) of \(analysisResult.totalDiscovered) analyzed")
            } else {
                parts.append("\(loaded) image\(loaded == 1 ? "" : "s") loaded into Triage")
            }
            if dupCount > 0 { parts.append("\(dupCount) already in Vault") }
            if skippedCount > 0 { parts.append("\(skippedCount) exact dup\(skippedCount == 1 ? "" : "s") skipped") }
            if autoCount > 0 { parts.append("\(autoCount) auto-tagged") }
            showToast(parts.joined(separator: " · "))
        }
    }

    // MARK: - Triage Actions

    public func selectTriageItem(_ item: TriageItem, multiSelect: Bool = false) {
        focusedTriageId = item.id
        if multiSelect {
            if selectedTriageIds.contains(item.id) {
                selectedTriageIds.remove(item.id)
            } else {
                selectedTriageIds.insert(item.id)
            }
        } else {
            selectedTriageIds = [item.id]
        }
    }

    public func setTriageDecision(_ decision: TriageDecision, for ids: Set<String>) {
        guard !ids.isEmpty else { return }
        for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
            triageItems[idx].decision = decision
        }
    }

    public func markFocusedTriageAndAdvance(_ decision: TriageDecision) {
        guard let current = focusedTriageItem else { return }
        setTriageDecision(decision, for: [current.id])
        stepFocusedTriage(delta: 1)
    }

    public func stepFocusedTriage(delta: Int) {
        let list = filteredTriageItems
        guard !list.isEmpty else { return }
        if let fid = focusedTriageId, let idx = list.firstIndex(where: { $0.id == fid }) {
            let nextIdx = max(0, min(list.count - 1, idx + delta))
            let next = list[nextIdx]
            focusedTriageId = next.id
            selectedTriageIds = [next.id]
        } else if let first = list.first {
            focusedTriageId = first.id
            selectedTriageIds = [first.id]
        }
    }

    public func assignCharacterToTriage(_ characterId: String?, ids: Set<String>) {
        for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
            triageItems[idx].assignedCharacterId = characterId
            if let cid = characterId {
                triageItems[idx].assignedSecondaryCharacterIds.remove(cid)
            }
            triageItems[idx].isCharacterAutoDetected = false
        }
    }

    public func toggleSecondaryCharacterOnTriage(_ characterId: String, ids: Set<String>) {
        let eligible = triageItems.filter { ids.contains($0.id) && $0.assignedCharacterId != characterId }
        guard !eligible.isEmpty else { return }
        let allHave = eligible.allSatisfy { $0.assignedSecondaryCharacterIds.contains(characterId) }
        for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
            guard triageItems[idx].assignedCharacterId != characterId else { continue }
            if allHave {
                triageItems[idx].assignedSecondaryCharacterIds.remove(characterId)
            } else {
                triageItems[idx].assignedSecondaryCharacterIds.insert(characterId)
            }
        }
    }

    public func toggleTagOnTriage(_ tagName: String, ids: Set<String>) {
        let targetItems = triageItems.filter { ids.contains($0.id) }
        guard !targetItems.isEmpty else { return }
        let catMap = tagCategoryMap
        let allHaveTag = targetItems.allSatisfy { item in
            item.assignedTags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
        }
        for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
            if allHaveTag {
                triageItems[idx].assignedTags = triageItems[idx].assignedTags.filter {
                    $0.caseInsensitiveCompare(tagName) != .orderedSame
                }
            } else {
                let withoutTag = triageItems[idx].assignedTags.filter {
                    $0.caseInsensitiveCompare(tagName) != .orderedSame
                }
                let updated = VaultRepository.toggleTag(tagName, in: Array(withoutTag), tagCategories: catMap)
                triageItems[idx].assignedTags = Set(updated)
            }
            triageItems[idx].autoTaggedTags = triageItems[idx].autoTaggedTags.filter {
                $0.caseInsensitiveCompare(tagName) != .orderedSame
            }
        }
    }

    public func clearAutoDetectedOnTriage(ids: Set<String>) {
        guard !ids.isEmpty else { return }
        var cleared = 0
        for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
            let autoTags = triageItems[idx].autoTaggedTags
            if !autoTags.isEmpty {
                let autoLower = Set(autoTags.map { $0.lowercased() })
                triageItems[idx].assignedTags = triageItems[idx].assignedTags.filter {
                    !autoLower.contains($0.lowercased())
                }
                triageItems[idx].autoTaggedTags.removeAll()
                cleared += 1
            }
            if triageItems[idx].isCharacterAutoDetected {
                triageItems[idx].assignedCharacterId = nil
                triageItems[idx].isCharacterAutoDetected = false
                cleared += 1
            }
        }
        if cleared > 0 {
            showToast("Cleared auto-detected suggestions.")
        }
    }

    public func addAndAssignTagToTriage(_ rawTag: String, category: String = "custom", ids: Set<String>) {
        let trimmed = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let tag = try repository.ensureTag(name: trimmed, category: category)
            tags = try repository.fetchTags()
            let catMap = tagCategoryMap
            for idx in triageItems.indices where ids.contains(triageItems[idx].id) {
                let withoutTag = triageItems[idx].assignedTags.filter {
                    $0.caseInsensitiveCompare(tag.name) != .orderedSame
                }
                let updated = VaultRepository.toggleTag(tag.name, in: Array(withoutTag), tagCategories: catMap)
                triageItems[idx].assignedTags = Set(updated)
                triageItems[idx].autoTaggedTags = triageItems[idx].autoTaggedTags.filter {
                    $0.caseInsensitiveCompare(tag.name) != .orderedSame
                }
            }
        } catch {
            showToast("Could not create tag: \(error.localizedDescription)")
        }
    }

    public func togglePresetTag(_ tagName: String) {
        let updated = VaultRepository.toggleTag(tagName, in: Array(triagePresetTags), tagCategories: tagCategoryMap)
        triagePresetTags = Set(updated)
    }

    public func applyPresetToAllUndecided() {
        let catMap = tagCategoryMap
        for idx in triageItems.indices where triageItems[idx].decision == .undecided {
            if let presetChar = triagePresetCharacterId {
                triageItems[idx].assignedCharacterId = presetChar
                triageItems[idx].isCharacterAutoDetected = false
            }
            for tag in triagePresetTags {
                let withoutTag = triageItems[idx].assignedTags.filter {
                    $0.caseInsensitiveCompare(tag) != .orderedSame
                }
                triageItems[idx].assignedTags = Set(VaultRepository.toggleTag(tag, in: Array(withoutTag), tagCategories: catMap))
                triageItems[idx].autoTaggedTags = triageItems[idx].autoTaggedTags.filter {
                    $0.caseInsensitiveCompare(tag) != .orderedSame
                }
            }
        }
        showToast("Applied preset to undecided triage images.")
    }

    public func previewTargetFilename(for item: TriageItem) -> String {
        let charName = characterName(for: item.assignedCharacterId)
        let shortId = String(item.id.prefix(4)).lowercased()
        if autoRenameOnCommit {
            return ImageIntegrityEngine.buildCleanFilename(
                characterName: charName,
                tags: Array(item.assignedTags),
                shortId: shortId,
                ext: item.sourceURL.pathExtension
            )
        }
        return item.filename
    }

    public func commitTriageToVault() {
        guard activeBatchToken == nil, !isCommitting, !isImporting, !isDroppingToBeat else {
            showToast("Another batch operation is already running.")
            return
        }
        let itemsToKeep = triageItems.filter { $0.decision == .keep }
        let itemsToReject = triageItems.filter { $0.decision == .reject }
        guard !itemsToKeep.isEmpty || !itemsToReject.isEmpty else {
            showToast("No images marked as Keep or Reject yet.")
            return
        }

        let totalOps = itemsToKeep.count + itemsToReject.count
        isCommitting = true
        let (batchToken, cancelFlag) = beginBatchProgress(
            kind: .vaultCommit,
            title: "Committing to Vault",
            initialPhase: "Saving \(totalOps) reviewed image\(totalOps == 1 ? "" : "s")…",
            initialTotal: totalOps
        )

        let vaultRoot = projectVaultDirectory(for: selectedProject)
        let moveSource = (importAction == .move)
        let trashRejected = (rejectAction == .moveToTrash)
        let shouldRename = autoRenameOnCommit
        let shouldEmbed = autoEmbedMetadataOnCommit
        let projectId = selectedProject?.id
        let charSnapshot = characters
        let repo = repository
        let publishCommitProgress: @Sendable (Int, String, Int, Int, Int, Int) -> Void = { [weak self] snapProc, filename, snapAdded, snapTrashed, snapSkipped, snapFailed in
            Task { @MainActor in
                guard let self, self.activeBatchToken == batchToken else { return }
                let cancelling = self.batchProgress?.isCancelling == true
                self.batchProgress?.processedCount = snapProc
                self.batchProgress?.currentFilename = filename
                self.batchProgress?.phaseText = cancelling
                    ? "Stopping safely after current file (\(snapProc) / \(totalOps))…"
                    : "Processing \(snapProc) / \(totalOps)"
                self.batchProgress?.statPills = [
                    BatchProgressStat(id: "committed", label: "Committed", value: "\(snapAdded)", tone: snapAdded > 0 ? .success : .neutral),
                    BatchProgressStat(id: "trashed", label: "Rejected", value: "\(snapTrashed)", tone: .neutral),
                    BatchProgressStat(id: "skipped", label: "Skipped/Removed", value: "\(snapSkipped)", tone: snapSkipped > 0 ? .warning : .neutral),
                    BatchProgressStat(id: "failed", label: "Failed", value: "\(snapFailed)", tone: snapFailed > 0 ? .warning : .neutral)
                ]
            }
        }

        Task {
            let summary = await Task.detached(priority: .userInitiated) {
                () -> (added: Int, skippedDup: Int, trashed: Int, removedOnly: Int, failed: Int, handledIds: Set<String>, wasCancelled: Bool) in
                let fm = FileManager.default
                try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)

                var added = 0
                var skippedDup = 0
                var trashed = 0
                var removedOnly = 0
                var failed = 0
                var processed = 0
                var handledIds = Set<String>()
                var lastEmit = Date().timeIntervalSinceReferenceDate

                func emitProgress(filename: String, force: Bool = false) {
                    let now = Date().timeIntervalSinceReferenceDate
                    guard force || processed == 1 || processed >= totalOps || (now - lastEmit) >= 0.05 else { return }
                    lastEmit = now
                    publishCommitProgress(processed, filename, added, trashed, skippedDup + removedOnly, failed)
                }

                for item in itemsToKeep {
                    if cancelFlag.isCancelled { break }
                    if item.duplicateOfAsset != nil {
                        skippedDup += 1
                        processed += 1
                        emitProgress(filename: item.filename)
                        continue
                    }

                    let charName = charSnapshot.first(where: { $0.id == item.assignedCharacterId })?.name
                    let folderSlug = charName.map { ImageIntegrityEngine.slugify($0) }.flatMap { $0.isEmpty ? nil : $0 } ?? "_Inbox"
                    let targetDir = vaultRoot.appendingPathComponent(folderSlug, isDirectory: true)
                    try? fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

                    let assetId = item.id
                    let shortId = String(assetId.prefix(4)).lowercased()
                    let ext = item.sourceURL.pathExtension.isEmpty ? "png" : item.sourceURL.pathExtension.lowercased()
                    let sortedTags = Array(item.assignedTags).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

                    let desiredFilename = shouldRename
                        ? ImageIntegrityEngine.buildCleanFilename(characterName: charName, tags: sortedTags, shortId: shortId, ext: ext)
                        : item.filename
                    let destURL = Self.uniqueDestinationURL(in: targetDir, filename: desiredFilename)

                    do {
                        if moveSource {
                            try fm.moveItem(at: item.sourceURL, to: destURL)
                        } else {
                            try fm.copyItem(at: item.sourceURL, to: destURL)
                        }

                        if shouldEmbed {
                            let meta = EmbeddedOmniVaultMetadata(
                                id: assetId,
                                character: charName,
                                tags: sortedTags,
                                pixelHash: item.pixelHash
                            )
                            _ = ImageIntegrityEngine.embedMetadata(into: destURL, payload: meta)
                        }

                        let currentSha = (try? ImageIntegrityEngine.computeFileSHA256(url: destURL)) ?? item.originalSha256
                        let finalSize = (try? fm.attributesOfItem(atPath: destURL.path)[.size] as? NSNumber)?.int64Value ?? item.fileSize

                        let asset = VaultAsset(
                            id: assetId,
                            shortId: shortId,
                            filename: destURL.lastPathComponent,
                            filePath: destURL.path,
                            originalFilename: item.filename,
                            originalSha256: item.originalSha256,
                            currentSha256: currentSha,
                            pixelHash: item.pixelHash,
                            dhash: item.dhash,
                            width: item.width,
                            height: item.height,
                            fileSize: finalSize,
                            fileExtension: ext,
                            characterId: item.assignedCharacterId,
                            secondaryCharacterIds: Array(item.assignedSecondaryCharacterIds)
                                .filter { $0 != item.assignedCharacterId }
                                .sorted(),
                            projectId: projectId,
                            storyChapter: nil,
                            rating: 0,
                            prompt: item.prompt,
                            negativePrompt: item.negativePrompt,
                            modelName: item.modelName,
                            seed: item.seed,
                            sourceTool: item.sourceTool,
                            tags: sortedTags
                        )
                        try repo.insertAsset(asset)
                        handledIds.insert(item.id)
                        added += 1
                    } catch {
                        failed += 1
                    }

                    processed += 1
                    emitProgress(filename: item.filename)
                }

                for item in itemsToReject {
                    if cancelFlag.isCancelled { break }
                    if trashRejected {
                        do {
                            try fm.trashItem(at: item.sourceURL, resultingItemURL: nil)
                            trashed += 1
                        } catch {
                            removedOnly += 1
                        }
                    } else {
                        removedOnly += 1
                    }
                    handledIds.insert(item.id)
                    processed += 1
                    emitProgress(filename: item.filename)
                }

                emitProgress(filename: "", force: true)
                return (added, skippedDup, trashed, removedOnly, failed, handledIds, cancelFlag.isCancelled)
            }.value

            // Keep undecided items, skipped duplicates, and any items not reached before Cancel
            triageItems.removeAll { summary.handledIds.contains($0.id) }
            selectedTriageIds = selectedTriageIds.intersection(Set(triageItems.map(\.id)))
            if let fid = focusedTriageId, !triageItems.contains(where: { $0.id == fid }) {
                focusedTriageId = triageItems.first?.id
            }

            reloadAll()
            isCommitting = false
            endBatchProgress(for: batchToken)

            var parts: [String] = []
            if summary.wasCancelled { parts.append("Commit cancelled") }
            if summary.added > 0 { parts.append("\(summary.added) committed to Vault") }
            if summary.trashed > 0 { parts.append("\(summary.trashed) moved to Trash") }
            if summary.removedOnly > 0 { parts.append("\(summary.removedOnly) removed") }
            if summary.skippedDup > 0 { parts.append("\(summary.skippedDup) duplicates skipped") }
            if summary.failed > 0 { parts.append("\(summary.failed) failed") }
            if !parts.isEmpty {
                showToast(parts.joined(separator: " · "))
            }
        }
    }

    nonisolated static func uniqueDestinationURL(in directory: URL, filename: String) -> URL {
        let fm = FileManager.default
        let candidate = directory.appendingPathComponent(filename)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let base = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        for n in 2...999 {
            let alt = ext.isEmpty ? "\(base)_\(n)" : "\(base)_\(n).\(ext)"
            let url = directory.appendingPathComponent(alt)
            if !fm.fileExists(atPath: url.path) {
                return url
            }
        }
        return directory.appendingPathComponent("\(UUID().uuidString).\(ext)")
    }

    // MARK: - Vault Filtering & Asset Operations

    public func toggleVaultTagFilter(_ tagName: String) {
        if let existing = filterTags.first(where: { $0.caseInsensitiveCompare(tagName) == .orderedSame }) {
            filterTags.remove(existing)
        } else {
            filterTags.insert(tagName)
        }
    }

    public func clearVaultFilters() {
        searchQuery = ""
        filterCharacterId = nil
        filterTags.removeAll()
        filterStoryUsage = .all
        filterQuickIssue = .none
        filterModelName = nil
        filterSourceTool = nil
        filterAssetIds = nil
    }

    public func openVaultAssetsFiltered(
        navState: NavigationState,
        characterId: String? = nil,
        tagName: String? = nil,
        storyUsage: StoryUsageFilter = .all,
        quickIssue: VaultQuickIssueFilter = .none,
        modelName: String? = nil,
        sourceTool: String? = nil,
        assetIds: Set<String>? = nil,
        focusAsset: VaultAsset? = nil
    ) {
        clearVaultFilters()
        filterCharacterId = characterId
        if let tagName, !tagName.isEmpty {
            filterTags.insert(tagName)
        }
        filterStoryUsage = storyUsage
        filterQuickIssue = quickIssue
        filterModelName = modelName
        filterSourceTool = sourceTool
        filterAssetIds = assetIds
        if let focusAsset {
            selectVaultAsset(focusAsset)
        }
        navState.openSubTab("vault.assets", in: .vault)
    }

    public func selectVaultAsset(_ asset: VaultAsset, multiSelect: Bool = false) {
        focusedAssetId = asset.id
        if multiSelect {
            if selectedAssetIds.contains(asset.id) {
                selectedAssetIds.remove(asset.id)
            } else {
                selectedAssetIds.insert(asset.id)
            }
        } else {
            selectedAssetIds = [asset.id]
        }
    }

    public func assignCharacterToAssets(_ characterId: String?, assetIds: Set<String>) {
        guard !assetIds.isEmpty else { return }
        for id in assetIds {
            try? repository.setAssetCharacter(assetId: id, characterId: characterId)
        }
        reloadAll()
        reembedMetadataForAssets(ids: assetIds)
        let name = characterName(for: characterId) ?? "No Character"
        showToast("Assigned character '\(name)'.")
    }

    public func toggleSecondaryCharacterOnAssets(_ characterId: String, assetIds: Set<String>) {
        let targets = assets.filter { assetIds.contains($0.id) && $0.characterId != characterId }
        guard !targets.isEmpty else {
            showToast("Character is already set as Primary on selection.")
            return
        }
        let allHave = targets.allSatisfy { $0.secondaryCharacterIds.contains(characterId) }
        for asset in targets {
            var next = asset.secondaryCharacterIds.filter { $0 != characterId }
            if !allHave {
                next.append(characterId)
            }
            try? repository.setAssetSecondaryCharacters(assetId: asset.id, characterIds: next)
        }
        reloadAll()
        let name = characterName(for: characterId) ?? "Character"
        showToast(allHave ? "Removed Co-Star '\(name)'." : "Added Co-Star '\(name)'.")
    }

    public func removeSecondaryCharacter(_ characterId: String, fromAssetId assetId: String) {
        guard let target = asset(forId: assetId) else { return }
        let next = target.secondaryCharacterIds.filter { $0 != characterId }
        try? repository.setAssetSecondaryCharacters(assetId: assetId, characterIds: next)
        reloadAll()
    }

    public func toggleTagOnAssets(_ tagName: String, assetIds: Set<String>) {
        let targets = assets.filter { assetIds.contains($0.id) }
        guard !targets.isEmpty else { return }
        let catMap = tagCategoryMap
        let allHaveTag = targets.allSatisfy { asset in
            asset.tags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
        }

        let todayKey = PublishPlannerEngine.dayKey(for: Date())
        for asset in targets {
            let nextTags: [String]
            if allHaveTag {
                nextTags = asset.tags.filter { $0.caseInsensitiveCompare(tagName) != .orderedSame }
            } else {
                let withoutTag = asset.tags.filter { $0.caseInsensitiveCompare(tagName) != .orderedSame }
                nextTags = VaultRepository.toggleTag(tagName, in: withoutTag, tagCategories: catMap)
            }
            try? repository.setAssetTags(assetId: asset.id, tags: nextTags)
            let wasFinished = asset.isFinished
            let nowFinished = nextTags.contains { WorkflowStage.stage(forTagName: $0) == .ready }
            if wasFinished != nowFinished, let pid = selectedProject?.id ?? asset.projectId {
                try? repository.logProductionActivity(
                    projectId: pid,
                    type: .artReady,
                    delta: nowFinished ? 1 : -1,
                    dayKey: todayKey,
                    assetId: asset.id
                )
            }
        }
        reloadAll()
        reembedMetadataForAssets(ids: assetIds)
    }

    public func setWorkflowStage(_ stage: WorkflowStage?, forAssetIds ids: Set<String>) {
        let targets = assets.filter { ids.contains($0.id) }
        guard !targets.isEmpty else { return }
        let todayKey = PublishPlannerEngine.dayKey(for: Date())
        do {
            if let stage {
                _ = try repository.ensureTag(name: stage.tag, category: "workflow")
            }
            for asset in targets {
                var filtered = asset.tags.filter { WorkflowStage.stage(forTagName: $0) == nil }
                if let stage {
                    filtered.append(stage.tag)
                }
                try repository.setAssetTags(assetId: asset.id, tags: filtered)
                let wasFinished = asset.isFinished
                let nowFinished = (stage == .ready)
                if wasFinished != nowFinished, let pid = selectedProject?.id ?? asset.projectId {
                    try? repository.logProductionActivity(
                        projectId: pid,
                        type: .artReady,
                        delta: nowFinished ? 1 : -1,
                        dayKey: todayKey,
                        assetId: asset.id
                    )
                }
            }
            reloadAll()
            reembedMetadataForAssets(ids: ids)
            if let stage {
                showToast("Set stage '\(stage.displayName)' on \(targets.count) image(s).")
            } else {
                showToast("Cleared workflow stage on \(targets.count) image(s).")
            }
        } catch {
            showToast("Workflow stage error: \(error.localizedDescription)")
        }
    }

    public func addAndAssignTag(_ rawTag: String, category: String = "custom", toAssetIds assetIds: Set<String>) {
        let trimmed = rawTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let tag = try repository.ensureTag(name: trimmed, category: category)
            tags = try repository.fetchTags()
            let catMap = tagCategoryMap
            for asset in assets where assetIds.contains(asset.id) {
                let withoutTag = asset.tags.filter { $0.caseInsensitiveCompare(tag.name) != .orderedSame }
                let nextTags = VaultRepository.toggleTag(tag.name, in: withoutTag, tagCategories: catMap)
                try repository.setAssetTags(assetId: asset.id, tags: nextTags)
            }
            reloadAll()
            reembedMetadataForAssets(ids: assetIds)
            showToast("Added tag '#\(tag.name)'.")
        } catch {
            showToast("Tag error: \(error.localizedDescription)")
        }
    }

    func reembedMetadataForAssets(ids: Set<String>) {
        guard autoEmbedMetadataOnCommit else { return }
        let targets = assets.filter { ids.contains($0.id) }
        let chars = characters
        let repo = repository
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)

        Task.detached(priority: .utility) {
            var updatedSigs: [String: String] = [:]
            for asset in targets {
                guard FileManager.default.fileExists(atPath: asset.filePath) else { continue }
                let charName = chars.first(where: { $0.id == asset.characterId })?.name
                let payload = EmbeddedOmniVaultMetadata(
                    id: asset.id,
                    character: charName,
                    tags: asset.tags,
                    pixelHash: asset.pixelHash
                )
                if ImageIntegrityEngine.embedMetadata(into: asset.fileURL, payload: payload),
                   let updatedSha = try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL) {
                    var updated = asset
                    updated.currentSha256 = updatedSha
                    try? repo.updateAsset(updated)
                    AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updated, exportRoot: exportRoot)
                    updatedSigs[asset.id] = ThumbnailCache.fileSignature(for: asset.fileURL)
                }
            }
            let finalSigs = updatedSigs
            await MainActor.run { [weak self] in
                for (k, v) in finalSigs {
                    self?.lastSeenVaultSignatures[k] = v
                }
                self?.reloadAll()
            }
        }
    }

    public func renameAsset(_ asset: VaultAsset, newBaseName: String) {
        let cleanBase = newBaseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBase.isEmpty else {
            showToast("Filename cannot be empty.")
            return
        }
        guard !cleanBase.contains("/") && !cleanBase.contains(":") else {
            showToast("Filename cannot contain '/' or ':'.")
            return
        }

        let ext = asset.fileExtension.isEmpty ? asset.fileURL.pathExtension : asset.fileExtension
        let newFilename = ext.isEmpty ? cleanBase : "\(cleanBase).\(ext)"
        let destURL = asset.fileURL.deletingLastPathComponent().appendingPathComponent(newFilename)

        if destURL.path == asset.filePath {
            renamingAsset = nil
            return
        }
        guard !FileManager.default.fileExists(atPath: destURL.path) else {
            showToast("File '\(newFilename)' already exists in this folder.")
            return
        }

        do {
            try FileManager.default.moveItem(at: asset.fileURL, to: destURL)
            var updated = asset
            updated.filename = newFilename
            updated.filePath = destURL.path
            try repository.updateAsset(updated)
            let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
            AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updated, exportRoot: exportRoot)
            lastSeenVaultSignatures[asset.id] = ThumbnailCache.fileSignature(for: destURL)
            ThumbnailCache.shared.invalidate(key: asset.id)
            renamingAsset = nil
            reloadAll()
            if quickLookAsset?.id == asset.id {
                quickLookAsset = self.asset(forId: asset.id)
            }
            ThumbnailCache.postChangeNotification(assetIds: [asset.id], filePaths: [asset.filePath, destURL.path])
            showToast("Renamed to '\(newFilename)'.")
        } catch {
            showToast("Rename failed: \(error.localizedDescription)")
        }
    }

    public func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func moveAssetToTrash(_ asset: VaultAsset) {
        do {
            if FileManager.default.fileExists(atPath: asset.filePath) {
                try FileManager.default.trashItem(at: asset.fileURL, resultingItemURL: nil)
            }
            try repository.deleteAssetRecord(id: asset.id)
            ThumbnailCache.shared.invalidate(key: asset.id)
            selectedAssetIds.remove(asset.id)
            if focusedAssetId == asset.id { focusedAssetId = nil }
            if quickLookAsset?.id == asset.id { quickLookAsset = nil }
            trashConfirmAsset = nil
            reloadAll()
            showToast("Moved '\(asset.filename)' to Trash.")
        } catch {
            showToast("Trash error: \(error.localizedDescription)")
        }
    }

    public func moveAssetsToTrash(_ targetAssets: [VaultAsset]) {
        guard !targetAssets.isEmpty else {
            batchTrashConfirmAssets = nil
            return
        }
        var removedCount = 0
        for asset in targetAssets {
            do {
                if FileManager.default.fileExists(atPath: asset.filePath) {
                    try FileManager.default.trashItem(at: asset.fileURL, resultingItemURL: nil)
                }
                try repository.deleteAssetRecord(id: asset.id)
                ThumbnailCache.shared.invalidate(key: asset.id)
                selectedAssetIds.remove(asset.id)
                if focusedAssetId == asset.id { focusedAssetId = nil }
                if quickLookAsset?.id == asset.id { quickLookAsset = nil }
                removedCount += 1
            } catch {
                continue
            }
        }
        batchTrashConfirmAssets = nil
        reloadAll()
        showToast("Moved \(removedCount) image(s) to Trash.")
    }

    // MARK: - Smart Auto-Tagger, Batch Rename, Prompt Edit & Vault Health

    public func prepareAutoTagProposals(for targetAssets: [VaultAsset]) {
        guard !targetAssets.isEmpty else {
            showToast("No images in scope to auto-tag.")
            return
        }
        let availableTags = tags
        let chars = characters
        let scannedCount = targetAssets.count

        Task {
            let proposals = await Task.detached(priority: .userInitiated) {
                SmartAutoTagger.buildProposals(
                    for: targetAssets,
                    availableTags: availableTags,
                    characters: chars
                )
            }.value

            let actionable = proposals.filter(\.hasChanges)
            if actionable.isEmpty {
                autoTagProposals = nil
                showToast("No new auto-tag suggestions found across \(scannedCount) image(s).")
            } else {
                autoTagScannedCount = scannedCount
                autoTagProposals = actionable
            }
        }
    }

    public func applyAutoTagProposals(_ selectedProposals: [AutoTagBatchProposal]) {
        let actionable = selectedProposals.filter(\.hasChanges)
        guard !actionable.isEmpty else {
            autoTagProposals = nil
            return
        }

        let catMap = tagCategoryMap
        var modifiedIds: Set<String> = []

        for proposal in actionable {
            guard let current = asset(forId: proposal.asset.id) else { continue }
            var didModify = false

            if current.characterId == nil, let charId = proposal.proposedCharacterId {
                try? repository.setAssetCharacter(assetId: current.id, characterId: charId)
                didModify = true
            }

            if !proposal.newTags.isEmpty {
                var merged = current.tags
                for tag in proposal.newTags {
                    let withoutTag = merged.filter { $0.caseInsensitiveCompare(tag) != .orderedSame }
                    merged = VaultRepository.toggleTag(tag, in: withoutTag, tagCategories: catMap)
                }
                try? repository.setAssetTags(assetId: current.id, tags: merged)
                didModify = true
            }

            if didModify {
                modifiedIds.insert(current.id)
            }
        }

        autoTagProposals = nil
        reloadAll()
        if !modifiedIds.isEmpty {
            reembedMetadataForAssets(ids: modifiedIds)
            showToast("Auto-tagged \(modifiedIds.count) image(s).")
        }
    }

    public func openBatchRename(for targetAssets: [VaultAsset]) {
        guard !targetAssets.isEmpty else {
            showToast("Select at least 1 image to rename.")
            return
        }
        batchRenameAssetsTarget = targetAssets
    }

    public func executeBatchRename(plans: [(asset: VaultAsset, desiredFilename: String)]) {
        let changing = plans.filter {
            let clean = $0.desiredFilename.trimmingCharacters(in: .whitespacesAndNewlines)
            return !clean.isEmpty && clean != $0.asset.filename
        }
        guard !changing.isEmpty else {
            batchRenameAssetsTarget = nil
            showToast("No filenames changed.")
            return
        }

        let fm = FileManager.default
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
        var staged: [(asset: VaultAsset, tempURL: URL, targetDir: URL, desiredFilename: String)] = []

        // Pass 1: Move to temp filenames to prevent swap or sequence-shift collisions
        for plan in changing {
            let srcURL = plan.asset.fileURL
            guard fm.fileExists(atPath: srcURL.path) else { continue }
            let dir = srcURL.deletingLastPathComponent()
            let ext = srcURL.pathExtension
            let tempName = ".omnivaultx_ren_\(UUID().uuidString)\(ext.isEmpty ? "" : ".\(ext)")"
            let tempURL = dir.appendingPathComponent(tempName)
            do {
                try fm.moveItem(at: srcURL, to: tempURL)
                staged.append((plan.asset, tempURL, dir, plan.desiredFilename))
            } catch {
                continue
            }
        }

        // Pass 2: Move temp files to final names + update SQLite & Affinity copies
        var renamedCount = 0
        var changedIds: Set<String> = []
        var changedPaths: Set<String> = []

        for item in staged {
            let destURL = Self.uniqueDestinationURL(in: item.targetDir, filename: item.desiredFilename)
            do {
                try fm.moveItem(at: item.tempURL, to: destURL)
                var updated = item.asset
                updated.filename = destURL.lastPathComponent
                updated.filePath = destURL.path
                try repository.updateAsset(updated)
                AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updated, exportRoot: exportRoot)
                lastSeenVaultSignatures[updated.id] = ThumbnailCache.fileSignature(for: destURL)
                ThumbnailCache.shared.invalidate(key: updated.id)
                changedIds.insert(updated.id)
                changedPaths.insert(item.asset.filePath)
                changedPaths.insert(destURL.path)
                renamedCount += 1
            } catch {
                try? fm.moveItem(at: item.tempURL, to: item.asset.fileURL)
            }
        }

        batchRenameAssetsTarget = nil
        reloadAll()
        if let ql = quickLookAsset, changedIds.contains(ql.id) {
            quickLookAsset = asset(forId: ql.id)
        }
        if !changedIds.isEmpty {
            ThumbnailCache.postChangeNotification(assetIds: changedIds, filePaths: changedPaths)
        }
        showToast("Renamed \(renamedCount) image(s).")
    }

    public func updateAssetPrompt(
        _ asset: VaultAsset,
        prompt: String,
        negativePrompt: String,
        modelName: String,
        seed: String
    ) {
        let fm = FileManager.default
        do {
            try repository.updateAssetPrompt(
                assetId: asset.id,
                prompt: prompt,
                negativePrompt: negativePrompt,
                modelName: modelName,
                seed: seed
            )

            var didEmbedFile = false
            if autoEmbedMetadataOnCommit && fm.fileExists(atPath: asset.filePath) {
                let promptOk = ImageIntegrityEngine.embedPromptMetadata(
                    into: asset.fileURL,
                    prompt: prompt,
                    negativePrompt: negativePrompt,
                    modelName: modelName,
                    seed: seed
                )
                let fp = ImageIntegrityEngine.computePixelFingerprint(url: asset.fileURL)
                let charName = characterName(for: asset.characterId)
                let metaOk = ImageIntegrityEngine.embedMetadata(
                    into: asset.fileURL,
                    payload: EmbeddedOmniVaultMetadata(
                        id: asset.id,
                        character: charName,
                        tags: asset.tags,
                        pixelHash: fp.pixelHash
                    )
                )
                didEmbedFile = promptOk || metaOk
                if didEmbedFile {
                    let finalSha = (try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL)) ?? asset.currentSha256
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
                    var updated = asset
                    updated.currentSha256 = finalSha
                    updated.pixelHash = fp.pixelHash
                    updated.dhash = fp.dhash
                    updated.width = fp.width
                    updated.height = fp.height
                    updated.fileSize = finalSize
                    let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)
                    AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updated, exportRoot: exportRoot)
                    lastSeenVaultSignatures[asset.id] = ThumbnailCache.fileSignature(for: asset.fileURL)
                }
            }

            reloadAll()
            if quickLookAsset?.id == asset.id {
                quickLookAsset = self.asset(forId: asset.id)
            }
            showToast(didEmbedFile ? "Prompt saved & embedded into file." : "Prompt saved to Vault database.")
        } catch {
            showToast("Prompt save error: \(error.localizedDescription)")
        }
    }

    public func openVaultHealthCheck() {
        isVaultHealthModalOpen = true
        runVaultHealthScan()
    }

    public func runVaultHealthScan() {
        guard !isScanningVaultHealth else { return }
        isScanningVaultHealth = true
        let currentAssets = assets
        let charsById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0.name) })

        Task {
            let report = await Task.detached(priority: .userInitiated) { () -> VaultHealthReport in
                let fm = FileManager.default
                var missing: [VaultAsset] = []
                var outOfSync: [VaultAsset] = []
                var untagged: [VaultAsset] = []
                var noChar: [VaultAsset] = []
                var noPrompt: [VaultAsset] = []

                for asset in currentAssets {
                    if asset.tags.isEmpty { untagged.append(asset) }
                    if !asset.hasAnyCharacter { noChar.append(asset) }
                    if (asset.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        noPrompt.append(asset)
                    }

                    guard fm.fileExists(atPath: asset.filePath) else {
                        missing.append(asset)
                        continue
                    }

                    let ext = (asset.fileExtension.isEmpty ? asset.fileURL.pathExtension : asset.fileExtension).lowercased()
                    if ["png", "jpg", "jpeg"].contains(ext) {
                        let meta = ImageIntegrityEngine.extractMetadata(from: asset.fileURL)
                        let expectedChar = asset.characterId.flatMap { charsById[$0] } ?? ""
                        let expectedTags = Set(asset.tags.map { $0.lowercased() })

                        let embedded = meta.embeddedMeta
                        let embeddedChar = embedded?.character ?? ""
                        let embeddedTags = Set((embedded?.tags ?? []).map { $0.lowercased() })

                        let isMissingOrMismatch = (embedded == nil)
                            || (embedded?.id != asset.id)
                            || (embeddedChar != expectedChar)
                            || (embeddedTags != expectedTags)
                        let isPromptMissingInFile = !(asset.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            && (meta.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

                        if isMissingOrMismatch || isPromptMissingInFile {
                            outOfSync.append(asset)
                        }
                    }
                }

                return VaultHealthReport(
                    totalAssets: currentAssets.count,
                    missingFileAssets: missing,
                    metadataOutOfSyncAssets: outOfSync,
                    untaggedAssets: untagged,
                    noCharacterAssets: noChar,
                    noPromptAssets: noPrompt
                )
            }.value

            vaultHealthReport = report
            isScanningVaultHealth = false
        }
    }

    public func reembedAllOutOfSyncMetadata() {
        guard !isRepairingMetadata,
              let targets = vaultHealthReport?.metadataOutOfSyncAssets,
              !targets.isEmpty else { return }

        isRepairingMetadata = true
        let charsById = Dictionary(uniqueKeysWithValues: characters.map { ($0.id, $0.name) })
        let repo = repository
        let exportRoot = URL(fileURLWithPath: affinityExportPath, isDirectory: true)

        Task {
            let outcome = await Task.detached(priority: .userInitiated) { () -> (repaired: Int, sigs: [String: String]) in
                let fm = FileManager.default
                var repaired = 0
                var sigs: [String: String] = [:]

                for asset in targets {
                    guard fm.fileExists(atPath: asset.filePath) else { continue }
                    let dbPrompt = (asset.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let fileMeta = ImageIntegrityEngine.extractMetadata(from: asset.fileURL)
                    if !dbPrompt.isEmpty && (fileMeta.prompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        _ = ImageIntegrityEngine.embedPromptMetadata(
                            into: asset.fileURL,
                            prompt: asset.prompt,
                            negativePrompt: asset.negativePrompt,
                            modelName: asset.modelName,
                            seed: asset.seed
                        )
                    }

                    let fp = ImageIntegrityEngine.computePixelFingerprint(url: asset.fileURL)
                    let payload = EmbeddedOmniVaultMetadata(
                        id: asset.id,
                        character: asset.characterId.flatMap { charsById[$0] },
                        tags: asset.tags,
                        pixelHash: fp.pixelHash
                    )
                    if ImageIntegrityEngine.embedMetadata(into: asset.fileURL, payload: payload),
                       let finalSha = try? ImageIntegrityEngine.computeFileSHA256(url: asset.fileURL) {
                        let finalSize = AffinitySyncEngine.fileStat(url: asset.fileURL)?.size ?? fp.fileSize
                        try? repo.updateAssetFileMetrics(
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
                        var updated = asset
                        updated.currentSha256 = finalSha
                        updated.pixelHash = fp.pixelHash
                        updated.dhash = fp.dhash
                        updated.width = fp.width
                        updated.height = fp.height
                        updated.fileSize = finalSize
                        AffinitySyncEngine.refreshUnmodifiedSyncedCopies(for: updated, exportRoot: exportRoot)
                        sigs[asset.id] = ThumbnailCache.fileSignature(for: asset.fileURL)
                        repaired += 1
                    }
                }
                return (repaired, sigs)
            }.value

            for (k, v) in outcome.sigs {
                lastSeenVaultSignatures[k] = v
            }
            isRepairingMetadata = false
            reloadAll()
            showToast("Re-embedded metadata into \(outcome.repaired) Vault file(s).")
            runVaultHealthScan()
        }
    }

    public func relocateMissingAsset(_ asset: VaultAsset) {
        let panel = NSOpenPanel()
        panel.title = "Relocate File for '\(asset.filename)'"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard AffinitySyncEngine.isReadableImage(url: url) else {
            showToast("Selected file is not a readable image.")
            return
        }

        do {
            let ext = url.pathExtension.isEmpty ? asset.fileExtension : url.pathExtension.lowercased()
            let fp = ImageIntegrityEngine.computePixelFingerprint(url: url)
            if autoEmbedMetadataOnCommit {
                _ = ImageIntegrityEngine.embedMetadata(
                    into: url,
                    payload: EmbeddedOmniVaultMetadata(
                        id: asset.id,
                        character: characterName(for: asset.characterId),
                        tags: asset.tags,
                        pixelHash: fp.pixelHash
                    )
                )
            }
            let sha = (try? ImageIntegrityEngine.computeFileSHA256(url: url)) ?? asset.currentSha256
            let size = AffinitySyncEngine.fileStat(url: url)?.size ?? fp.fileSize
            try repository.updateAssetFileMetrics(
                assetId: asset.id,
                filename: url.lastPathComponent,
                filePath: url.path,
                fileExtension: ext,
                currentSha256: sha,
                pixelHash: fp.pixelHash,
                dhash: fp.dhash,
                width: fp.width,
                height: fp.height,
                fileSize: size
            )
            ThumbnailCache.shared.invalidate(key: asset.id)
            lastSeenVaultSignatures[asset.id] = ThumbnailCache.fileSignature(for: url)
            reloadAll()
            ThumbnailCache.postChangeNotification(assetIds: [asset.id], filePaths: [url.path])
            showToast("Relocated '\(url.lastPathComponent)'.")
            runVaultHealthScan()
        } catch {
            showToast("Relocate error: \(error.localizedDescription)")
        }
    }

    public func removeMissingAssetRecord(_ asset: VaultAsset) {
        do {
            try repository.deleteAssetRecord(id: asset.id)
            ThumbnailCache.shared.invalidate(key: asset.id)
            selectedAssetIds.remove(asset.id)
            if focusedAssetId == asset.id { focusedAssetId = nil }
            if quickLookAsset?.id == asset.id { quickLookAsset = nil }
            reloadAll()
            showToast("Removed missing record '\(asset.filename)'.")
            runVaultHealthScan()
        } catch {
            showToast("Remove error: \(error.localizedDescription)")
        }
    }

    // MARK: - Projects, Characters, Tags & Settings CRUD

    public func createProject(name: String, volume: String = "Vol. 01", status: String = "ACTIVE") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let proj = try repository.createProject(name: trimmed, volume: volume, status: status)
            let projDir = projectVaultDirectory(for: proj)
            try? FileManager.default.createDirectory(at: projDir, withIntermediateDirectories: true)
            isReloadingAll = true
            projects = try repository.fetchProjects()
            isReloadingAll = false
            selectedProjectId = proj.id
            showToast("Created project '\(proj.name)' (\(proj.folderSlug)/).")
        } catch {
            isReloadingAll = false
            showToast("Project error: \(error.localizedDescription)")
        }
    }

    @discardableResult
    public func createCharacter(name: String, species: String = "", role: String = "", notes: String = "") -> VaultCharacter? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let char = try repository.createCharacter(
                projectId: selectedProject?.id,
                name: trimmed,
                species: species,
                role: role,
                notes: notes
            )
            reloadAll()
            selectedCharacterId = char.id
            showToast("Created character '\(char.name)'.")
            return char
        } catch {
            showToast("Character error: \(error.localizedDescription)")
            return nil
        }
    }

    public func updateCharacter(_ character: VaultCharacter) {
        do {
            try repository.updateCharacter(character)
            reloadAll()
            showToast("Saved character '\(character.name)'.")
        } catch {
            showToast("Save error: \(error.localizedDescription)")
        }
    }

    public func setCharacterPortrait(character: VaultCharacter, asset: VaultAsset) {
        var updated = character
        updated.portraitAssetId = asset.id
        updateCharacter(updated)
    }

    public func deleteCharacter(_ character: VaultCharacter) {
        do {
            try repository.deleteCharacter(id: character.id)
            if selectedCharacterId == character.id { selectedCharacterId = nil }
            if filterCharacterId == character.id { filterCharacterId = nil }
            if triagePresetCharacterId == character.id { triagePresetCharacterId = nil }
            if storyOverviewSelection?.characterId == character.id { storyOverviewSelection = nil }
            if case .characterReserve(let cid) = vaultOverviewSelection, cid == character.id {
                vaultOverviewSelection = nil
            }
            reloadAll()
            showToast("Deleted character '\(character.name)' (Vault images kept).")
        } catch {
            showToast("Delete error: \(error.localizedDescription)")
        }
    }

    public func createTag(name: String, category: String = "custom") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let tag = try repository.ensureTag(name: trimmed, category: category)
            reloadAll()
            showToast("Created tag '#\(tag.name)'.")
        } catch {
            showToast("Tag error: \(error.localizedDescription)")
        }
    }

    public func deleteTag(_ tagName: String) {
        do {
            try repository.deleteTag(name: tagName)
            filterTags.remove(tagName)
            triagePresetTags.remove(tagName)
            if case .tagDetail(let selectedTag) = vaultOverviewSelection,
               selectedTag.caseInsensitiveCompare(tagName) == .orderedSame {
                vaultOverviewSelection = nil
            }
            reloadAll()
            showToast("Removed tag '#\(tagName)'.")
        } catch {
            showToast("Tag error: \(error.localizedDescription)")
        }
    }

    public func chooseManagedVaultFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Managed Vault Folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            managedVaultPath = url.path
            showToast("Vault folder set: \(url.lastPathComponent)")
        }
    }

    public func chooseAffinityExportFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Affinity Export Folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            affinityExportPath = url.path
            showToast("Affinity export folder set: \(url.lastPathComponent)")
        }
    }

    // MARK: - Story Helpers, Placement & Affinity Sync

    public var availableStoryTemplates: [StoryTemplateDocument] {
        let builtIns = StoryTemplateCatalog.builtInTemplates()
        let builtInIds = Set(builtIns.map(\.id))
        var result = builtIns
        var seenCustomIds: Set<String> = []
        for doc in customTemplates where !builtInIds.contains(doc.id) {
            if seenCustomIds.insert(doc.id).inserted {
                result.append(doc)
            }
        }
        return result
    }

    public func isCustomTemplate(_ doc: StoryTemplateDocument) -> Bool {
        customTemplates.contains { $0.id == doc.id }
    }

    public func deleteCustomTemplate(_ doc: StoryTemplateDocument) {
        do {
            try StoryTemplateCatalog.deleteCustomTemplate(id: doc.id)
            customTemplates.removeAll { $0.id == doc.id }
            showToast("Deleted custom template '\(doc.template.name)'.")
        } catch {
            showToast("Could not delete template: \(error.localizedDescription)")
        }
    }

    public var selectedChapter: StoryChapter? {
        guard let cid = selectedChapterId else { return storyChapters.first }
        return storyChapters.first(where: { $0.id == cid }) ?? storyChapters.first
    }

    public var selectedBeat: StoryBeat? {
        if let bid = selectedBeatId, let match = storyBeats.first(where: { $0.id == bid }) {
            return match
        }
        if let chapter = selectedChapter {
            return storyBeats.first(where: { $0.chapterId == chapter.id })
        }
        return storyBeats.first
    }

    public var selectedPlacement: StoryPlacement? {
        guard let pid = selectedPlacementId else { return nil }
        return storyPlacements.first(where: { $0.id == pid })
    }

    public func beats(forChapterId chapterId: String) -> [StoryBeat] {
        storyBeats.filter { $0.chapterId == chapterId }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public func placements(forBeatId beatId: String) -> [StoryPlacement] {
        storyPlacements.filter { $0.beatId == beatId }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public func placementCount(forChapterId chapterId: String) -> Int {
        let beatIds = Set(beats(forChapterId: chapterId).map(\.id))
        return storyPlacements.filter { beatIds.contains($0.beatId) }.count
    }

    public func placementCount(forAssetId assetId: String) -> Int {
        storyPlacements.filter { $0.assetId == assetId }.count
    }

    public func asset(forId assetId: String) -> VaultAsset? {
        assetsById[assetId]
    }

    public func validateStoryTemplate(_ doc: StoryTemplateDocument) -> StoryTemplateValidationReport {
        StoryTemplateValidationEngine.validate(
            template: doc,
            characters: characters,
            knownTags: tags
        )
    }

    @discardableResult
    public func requestTemplateAction(
        _ doc: StoryTemplateDocument,
        action: PendingTemplateActionKind,
        characterMappingOverride: [String: String]? = nil
    ) -> Bool {
        let validation = validateStoryTemplate(doc)
        if validation.hasHardErrors {
            blockedTemplateValidation = PendingTemplateValidationState(
                document: doc,
                action: action,
                report: validation
            )
            return false
        }

        var combinedMap = validation.autoCharacterMapping
        if let override = characterMappingOverride {
            for (k, v) in override {
                combinedMap[k.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = v
            }
        }

        let requiredSlots = doc.requiredCharacters ?? []
        let validCharIds = Set(characters.map(\.id))
        let mappedValues = requiredSlots.compactMap { combinedMap[$0.key.lowercased()] }
        let allMapped = mappedValues.count == requiredSlots.count
            && Set(mappedValues).count == requiredSlots.count
            && mappedValues.allSatisfy { validCharIds.contains($0) }

        if !allMapped {
            disambiguationTemplateValidation = PendingTemplateValidationState(
                document: doc,
                action: action,
                report: validation
            )
            return false
        }

        switch action {
        case .importFromDisk:
            ensureDeclaredCustomTags(in: doc)
            do {
                try StoryTemplateCatalog.saveCustomTemplate(doc)
            } catch {
                showToast("Could not save custom template: \(error.localizedDescription)")
                return false
            }
            customTemplates.removeAll { $0.id == doc.id }
            customTemplates.append(doc)

            let hasExistingStory = !storyChapters.isEmpty || !storyPlacements.isEmpty
            if hasExistingStory {
                pendingImportedTemplateChoice = PendingImportedTemplateChoice(
                    document: doc,
                    characterMapping: combinedMap,
                    resolvedTagMap: validation.resolvedTagMap
                )
                showToast("Imported '\(doc.template.name)' — choose Replace, Append, or Keep in Gallery.")
                return false
            } else {
                return executeApplyTemplate(
                    doc,
                    append: false,
                    resolvedCharacterMap: combinedMap,
                    resolvedTagMap: validation.resolvedTagMap
                )
            }

        case .apply, .replace:
            return executeApplyTemplate(
                doc,
                append: false,
                resolvedCharacterMap: combinedMap,
                resolvedTagMap: validation.resolvedTagMap
            )

        case .append:
            return executeApplyTemplate(
                doc,
                append: true,
                resolvedCharacterMap: combinedMap,
                resolvedTagMap: validation.resolvedTagMap
            )
        }
    }

    @discardableResult
    public func createMissingTemplateTagsAndRetry(
        for state: PendingTemplateValidationState,
        categoryId: String = "custom"
    ) -> Bool {
        var uniqueTagNames: [String] = []
        var seenLower: Set<String> = []
        for issue in state.report.tagIssues {
            let clean = issue.rawTagName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if seenLower.insert(clean.lowercased()).inserted {
                uniqueTagNames.append(clean)
            }
        }
        guard !uniqueTagNames.isEmpty else { return false }

        let resolvedCatId = TagTaxonomy.category(forCategoryId: categoryId)?.id ?? "custom"
        let catDisplay = TagTaxonomy.category(forCategoryId: resolvedCatId)?.displayName ?? "Custom & Production"

        do {
            for tagName in uniqueTagNames {
                _ = try repository.ensureTag(name: tagName, category: resolvedCatId)
            }
            tags = try repository.fetchTags()
            blockedTemplateValidation = nil
            showToast("Created \(uniqueTagNames.count) tag(s) in '\(catDisplay)'.")
        } catch {
            showToast("Failed to create tags: \(error.localizedDescription)")
            return false
        }

        let recheck = validateStoryTemplate(state.document)
        let hasExistingStory = !storyChapters.isEmpty || !storyPlacements.isEmpty
        let willPresentNextSheet = recheck.hasHardErrors
            || recheck.needsDisambiguation
            || (state.action == .importFromDisk && hasExistingStory)

        if willPresentNextSheet {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self else { return }
                _ = self.requestTemplateAction(state.document, action: state.action)
            }
            return false
        } else {
            return requestTemplateAction(state.document, action: state.action)
        }
    }

    private func ensureDeclaredCustomTags(in doc: StoryTemplateDocument) {
        let declared = doc.customTags ?? []
        guard !declared.isEmpty else { return }
        var createdAny = false
        for item in declared {
            let clean = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let resolvedCat = TagTaxonomy.category(forTagName: clean)?.id
                ?? TagTaxonomy.category(forCategoryId: item.category)?.id
                ?? "custom"
            if (try? repository.ensureTag(name: clean, category: resolvedCat)) != nil {
                createdAny = true
            }
        }
        if createdAny, let refreshed = try? repository.fetchTags() {
            tags = refreshed
        }
    }

    @discardableResult
    public func completeDisambiguatedTemplateAction(
        _ state: PendingTemplateValidationState,
        manualMapping: [String: String]
    ) -> Bool {
        disambiguationTemplateValidation = nil
        var combined = state.report.autoCharacterMapping
        for (k, v) in manualMapping {
            combined[k.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = v
        }

        if state.action == .importFromDisk && (!storyChapters.isEmpty || !storyPlacements.isEmpty) {
            ensureDeclaredCustomTags(in: state.document)
            do {
                try StoryTemplateCatalog.saveCustomTemplate(state.document)
            } catch {
                showToast("Could not save custom template: \(error.localizedDescription)")
                return false
            }
            customTemplates.removeAll { $0.id == state.document.id }
            customTemplates.append(state.document)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self else { return }
                self.pendingImportedTemplateChoice = PendingImportedTemplateChoice(
                    document: state.document,
                    characterMapping: combined,
                    resolvedTagMap: state.report.resolvedTagMap
                )
            }
            showToast("Imported '\(state.document.template.name)' — choose Replace, Append, or Keep in Gallery.")
            return false
        }

        return requestTemplateAction(state.document, action: state.action, characterMappingOverride: combined)
    }

    @discardableResult
    public func completeImportedTemplateChoice(
        _ choice: PendingImportedTemplateChoice,
        mode: ImportedTemplateApplyMode
    ) -> Bool {
        pendingImportedTemplateChoice = nil
        switch mode {
        case .saveOnly:
            showToast("Saved '\(choice.document.template.name)' to Story Templates gallery.")
            return false
        case .replace:
            return executeApplyTemplate(
                choice.document,
                append: false,
                resolvedCharacterMap: choice.characterMapping,
                resolvedTagMap: choice.resolvedTagMap
            )
        case .append:
            return executeApplyTemplate(
                choice.document,
                append: true,
                resolvedCharacterMap: choice.characterMapping,
                resolvedTagMap: choice.resolvedTagMap
            )
        }
    }

    @discardableResult
    public func applyTemplate(
        _ doc: StoryTemplateDocument,
        characterMappingOverride: [String: String]? = nil
    ) -> Bool {
        requestTemplateAction(doc, action: .apply, characterMappingOverride: characterMappingOverride)
    }

    @discardableResult
    public func appendTemplate(
        _ doc: StoryTemplateDocument,
        characterMappingOverride: [String: String]? = nil
    ) -> Bool {
        requestTemplateAction(doc, action: .append, characterMappingOverride: characterMappingOverride)
    }

    @discardableResult
    private func executeApplyTemplate(
        _ doc: StoryTemplateDocument,
        append: Bool,
        resolvedCharacterMap: [String: String],
        resolvedTagMap: [String: String]
    ) -> Bool {
        guard let project = selectedProject else { return false }
        do {
            let chapterIds = try repository.applyStoryTemplate(
                doc,
                toProjectId: project.id,
                append: append,
                resolvedCharacterMap: resolvedCharacterMap,
                resolvedTagMap: resolvedTagMap
            )
            if append {
                reloadAll()
                if let firstNewId = chapterIds.first {
                    selectedChapterId = firstNewId
                    selectedBeatId = beats(forChapterId: firstNewId).first?.id
                    selectedPlacementId = nil
                }
                let qSuffix = doc.totalQuotaRuleCount > 0 ? ", \(storyQuotas.count) story quota(s)" : ""
                showToast("Appended '\(doc.template.name)' (+\(chapterIds.count) chapter(s)\(qSuffix)).")
            } else {
                selectedChapterId = nil
                selectedBeatId = nil
                selectedPlacementId = nil
                selectedStoryQuotaId = nil
                reloadAll()
                let qSuffix = storyQuotas.isEmpty ? "" : ", \(storyQuotas.count) story quota(s)"
                showToast("Applied '\(doc.template.name)' (\(storyChapters.count) chapters, \(storyBeats.count) beats\(qSuffix)).")
            }
            return true
        } catch {
            showToast("Template error: \(error.localizedDescription)")
            return false
        }
    }

    public func importStoryTemplateJSON() {
        let panel = NSOpenPanel()
        panel.title = "Import Story Template JSON"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let doc = try StoryTemplateCatalog.parseJSON(url: url)
            requestTemplateAction(doc, action: .importFromDisk)
        } catch {
            showToast("Invalid Story Template JSON: \(error.localizedDescription)")
        }
    }

    public func downloadSampleStoryTemplateJSON() {
        let doc = StoryTemplateCatalog.sampleQuotaTemplateDocument()
        let panel = NSSavePanel()
        panel.title = "Download Sample Story Template JSON (v1.1.0)"
        panel.nameFieldStringValue = "omnivault_story_template_v1.1_sample.json"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try StoryTemplateCatalog.exportTemplateJSON(doc, to: url)
            showToast("Saved sample template '\(url.lastPathComponent)'.")
        } catch {
            showToast("Sample download error: \(error.localizedDescription)")
        }
    }

    public func copySampleStoryTemplateJSON() {
        let jsonString = StoryTemplateCatalog.sampleQuotaTemplateJSONString()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(jsonString, forType: .string)
        showToast("Copied v1.1.0 sample Story Template JSON to clipboard.")
    }

    public func exportCurrentStoryAsTemplateJSON() {
        let projectName = selectedProject?.name ?? "Story"
        let doc = StoryTemplateCatalog.buildTemplateFromProject(
            projectName: projectName,
            chapters: storyChapters,
            beats: storyBeats,
            characters: characters,
            storyQuotas: storyQuotas,
            tags: tags
        )

        let slug = ImageIntegrityEngine.slugify(projectName)
        let defaultFilename = (slug.isEmpty ? "story" : slug) + "_story_template.json"

        let panel = NSSavePanel()
        panel.title = "Export Story as Template JSON"
        panel.nameFieldStringValue = defaultFilename
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try StoryTemplateCatalog.exportTemplateJSON(doc, to: url)
            showToast("Exported template '\(url.lastPathComponent)' (\(doc.sections.count) chapters, \(doc.totalQuotaRuleCount) quota(s)).")
        } catch {
            showToast("Template export error: \(error.localizedDescription)")
        }
    }

    public func createChapter(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let project = selectedProject else { return }
        do {
            let chapter = try repository.createChapter(projectId: project.id, title: trimmed)
            reloadStory()
            selectedChapterId = chapter.id
            selectedBeatId = beats(forChapterId: chapter.id).first?.id
            showToast("Chapter '\(chapter.title)' created.")
        } catch {
            showToast("Chapter error: \(error.localizedDescription)")
        }
    }

    public func deleteChapter(_ chapter: StoryChapter) {
        do {
            try repository.deleteChapter(id: chapter.id)
            if selectedChapterId == chapter.id {
                selectedChapterId = nil
                selectedBeatId = nil
            }
            reloadAll()
            showToast("Chapter '\(chapter.title)' removed (Vault assets untouched).")
        } catch {
            showToast("Delete error: \(error.localizedDescription)")
        }
    }

    public func createBeat(inChapterId chapterId: String, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let beat = try repository.createBeat(chapterId: chapterId, title: trimmed)
            reloadStory()
            selectedChapterId = chapterId
            selectedBeatId = beat.id
            showToast("Beat '\(beat.title)' added.")
        } catch {
            showToast("Beat error: \(error.localizedDescription)")
        }
    }

    public func updateBeat(_ beat: StoryBeat, silent: Bool = false) {
        do {
            try repository.updateBeat(beat)
            reloadStory()
            if !silent {
                showToast("Beat '\(beat.title)' saved.")
            }
        } catch {
            showToast("Save error: \(error.localizedDescription)")
        }
    }

    public func createStoryBoardChapter(
        title: String,
        purpose: String = "",
        targetPages: Int = 10,
        colorHex: String = "#A52338",
        includeStarterBeat: Bool = false
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let project = selectedProject else { return }
        do {
            let chapter = try repository.createChapter(
                projectId: project.id,
                title: trimmed,
                colorHex: colorHex,
                purpose: purpose,
                targetPages: max(1, targetPages),
                includeStarterBeat: includeStarterBeat
            )
            reloadStory()
            selectedChapterId = chapter.id
            selectedBeatId = beats(forChapterId: chapter.id).first?.id
            selectedPlacementId = nil
            showToast("Chapter '\(chapter.title)' created.")
        } catch {
            showToast("Chapter error: \(error.localizedDescription)")
        }
    }

    public func updateChapter(_ chapter: StoryChapter, silent: Bool = false) {
        do {
            try repository.updateChapter(chapter)
            reloadStory()
            if !silent {
                showToast("Chapter '\(chapter.title)' saved.")
            }
        } catch {
            showToast("Chapter save error: \(error.localizedDescription)")
        }
    }

    public func moveChapter(_ chapter: StoryChapter, delta: Int) {
        guard let project = selectedProject else { return }
        var ordered = storyChapters.map(\.id)
        guard let idx = ordered.firstIndex(of: chapter.id) else { return }
        let targetIdx = idx + delta
        guard ordered.indices.contains(targetIdx), targetIdx != idx else { return }
        let moved = ordered.remove(at: idx)
        ordered.insert(moved, at: targetIdx)
        do {
            try repository.reorderChapters(projectId: project.id, orderedIds: ordered)
            reloadStory()
            selectedChapterId = chapter.id
        } catch {
            showToast("Chapter reorder error: \(error.localizedDescription)")
        }
    }

    public func syncChapterTargetToBeatSum(_ chapter: StoryChapter) {
        let beatSum = beats(forChapterId: chapter.id).reduce(0) { $0 + $1.targetPages }
        let target = max(1, beatSum)
        var updated = chapter
        updated.targetPages = target
        do {
            try repository.updateChapter(updated)
            reloadStory()
            showToast("Updated '\(chapter.title)' target to \(target) pages.")
        } catch {
            showToast("Sync target error: \(error.localizedDescription)")
        }
    }

    public func createStoryBoardBeat(
        inChapterId chapterId: String,
        title: String,
        description: String = "",
        targetPages: Int = 2
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let safePages = max(1, targetPages)
        let existingBeats = beats(forChapterId: chapterId)
        let currentBeatSum = existingBeats.reduce(0) { $0 + $1.targetPages }
        let existingChapter = storyChapters.first(where: { $0.id == chapterId })
        let shouldAutoGrowTarget = existingChapter.map {
            existingBeats.isEmpty || $0.targetPages == currentBeatSum
        } ?? false

        do {
            let beat = try repository.createBeat(
                chapterId: chapterId,
                title: trimmed,
                description: description,
                targetPages: safePages
            )
            if shouldAutoGrowTarget, var ch = existingChapter {
                let newTarget = existingBeats.isEmpty ? max(ch.targetPages, safePages) : (currentBeatSum + safePages)
                if ch.targetPages != newTarget {
                    ch.targetPages = max(1, newTarget)
                    try repository.updateChapter(ch)
                }
            }
            reloadStory()
            selectedChapterId = chapterId
            selectedBeatId = beat.id
            selectedPlacementId = nil
            showToast("Beat '\(beat.title)' added.")
        } catch {
            showToast("Beat error: \(error.localizedDescription)")
        }
    }

    public func moveBeat(_ beat: StoryBeat, delta: Int) {
        let chapterBeats = beats(forChapterId: beat.chapterId)
        guard let idx = chapterBeats.firstIndex(where: { $0.id == beat.id }) else { return }
        let newIndex = idx + delta
        guard chapterBeats.indices.contains(newIndex), newIndex != idx else { return }
        moveBeatInMemory(chapterId: beat.chapterId, fromIndex: idx, toIndex: newIndex)
        persistBeatOrder(forChapterId: beat.chapterId)
        selectedChapterId = beat.chapterId
        selectedBeatId = beat.id
        selectedPlacementId = nil
    }

    public func moveBeat(_ beat: StoryBeat, toChapterId targetChapterId: String) {
        guard beat.chapterId != targetChapterId else { return }
        let targetTitle = storyChapters.first(where: { $0.id == targetChapterId })?.title ?? "target chapter"
        do {
            try repository.moveBeat(beatId: beat.id, toChapterId: targetChapterId)
            reloadStory()
            selectedChapterId = targetChapterId
            selectedBeatId = beat.id
            selectedPlacementId = nil
            showToast("Moved '\(beat.title)' to '\(targetTitle)'.")
        } catch {
            showToast("Move beat error: \(error.localizedDescription)")
        }
    }

    // MARK: - Story Scratchpad Ideas

    public func createScratchpadIdea(
        title: String,
        notes: String = "",
        estimatedPages: Int = 2
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let project = selectedProject else { return }
        do {
            _ = try repository.createScratchpadIdea(
                projectId: project.id,
                title: trimmed,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                estimatedPages: max(1, estimatedPages)
            )
            reloadStory()
            showToast("Added '\(trimmed)' to Loose Ideas.")
        } catch {
            showToast("Idea error: \(error.localizedDescription)")
        }
    }

    public func updateScratchpadIdea(_ idea: StoryScratchpadIdea, silent: Bool = true) {
        do {
            try repository.updateScratchpadIdea(idea)
            reloadStory()
            if !silent {
                showToast("Saved idea '\(idea.title)'.")
            }
        } catch {
            showToast("Idea save error: \(error.localizedDescription)")
        }
    }

    public func deleteScratchpadIdea(_ idea: StoryScratchpadIdea) {
        do {
            try repository.deleteScratchpadIdea(id: idea.id)
            reloadStory()
            showToast("Removed '\(idea.title)' from Loose Ideas.")
        } catch {
            showToast("Idea delete error: \(error.localizedDescription)")
        }
    }

    public func promoteScratchpadIdea(_ idea: StoryScratchpadIdea, toChapterId targetChapterId: String) {
        let targetTitle = storyChapters.first(where: { $0.id == targetChapterId })?.title ?? "chapter"
        do {
            let beat = try repository.promoteScratchpadIdeaToBeat(
                ideaId: idea.id,
                targetChapterId: targetChapterId
            )
            reloadStory()
            selectedChapterId = targetChapterId
            selectedBeatId = beat.id
            selectedPlacementId = nil
            showToast("Promoted '\(idea.title)' to '\(targetTitle)'.")
        } catch {
            showToast("Promote idea error: \(error.localizedDescription)")
        }
    }

    public func deleteBeat(_ beat: StoryBeat) {
        do {
            try repository.deleteBeat(id: beat.id)
            if selectedBeatId == beat.id { selectedBeatId = nil }
            reloadAll()
            showToast("Beat '\(beat.title)' removed (Vault assets untouched).")
        } catch {
            showToast("Delete error: \(error.localizedDescription)")
        }
    }

    public func moveBeatInMemory(chapterId: String, fromIndex: Int, toIndex: Int) {
        var ordered = beats(forChapterId: chapterId)
        guard fromIndex != toIndex,
              ordered.indices.contains(fromIndex),
              ordered.indices.contains(toIndex) else {
            return
        }
        let moved = ordered.remove(at: fromIndex)
        ordered.insert(moved, at: toIndex)
        let orderById = Dictionary(uniqueKeysWithValues: ordered.enumerated().map { ($1.id, $0) })
        for i in storyBeats.indices {
            if let newOrder = orderById[storyBeats[i].id] {
                storyBeats[i].sortOrder = newOrder
            }
        }
    }

    public func persistBeatOrder(forChapterId chapterId: String) {
        let orderedIds = beats(forChapterId: chapterId).map(\.id)
        guard !orderedIds.isEmpty else { return }
        do {
            try repository.reorderBeats(chapterId: chapterId, orderedIds: orderedIds)
            reloadStory()
        } catch {
            showToast("Beat reorder error: \(error.localizedDescription)")
        }
    }

    public func placeVaultAsset(_ asset: VaultAsset, intoBeat beat: StoryBeat) {
        guard let project = selectedProject else { return }
        if storyPlacements.contains(where: { $0.beatId == beat.id && $0.assetId == asset.id }) {
            showToast("Already placed in '\(beat.title)'.")
            return
        }

        do {
            let existing = try repository.placementLocations(forAssetId: asset.id, inProjectId: project.id)
            if !existing.isEmpty {
                let chapter = storyChapters.first(where: { $0.id == beat.chapterId })
                    ?? StoryChapter(id: beat.chapterId, projectId: project.id, title: "Chapter", sortOrder: 0)
                let conflict = StoryPlacementConflict(
                    asset: asset,
                    targetBeat: beat,
                    targetChapter: chapter,
                    existingLocations: existing
                )
                storyConflictQueue.append(conflict)
                return
            }

            let placed = try repository.addPlacement(beatId: beat.id, assetId: asset.id)
            reloadAll()
            selectedPlacementId = placed.id
            showToast("Placed '\(asset.filename)' in '\(beat.title)'.")
        } catch {
            showToast("Placement error: \(error.localizedDescription)")
        }
    }

    public func resolveCurrentConflict(_ resolution: ConflictResolution) {
        guard !storyConflictQueue.isEmpty else { return }
        let conflict = storyConflictQueue.removeFirst()
        guard let project = selectedProject else { return }

        do {
            switch resolution {
            case .moveHere:
                try repository.movePlacementsForAsset(
                    assetId: conflict.asset.id,
                    projectId: project.id,
                    toBeatId: conflict.targetBeat.id
                )
                reloadAll()
                showToast("Moved '\(conflict.asset.filename)' to '\(conflict.targetBeat.title)'.")
            case .reuseInBoth:
                let placed = try repository.addPlacement(beatId: conflict.targetBeat.id, assetId: conflict.asset.id)
                reloadAll()
                selectedPlacementId = placed.id
                showToast("Reused '\(conflict.asset.filename)' in '\(conflict.targetBeat.title)'.")
            case .cancel:
                break
            }
        } catch {
            showToast("Conflict resolution error: \(error.localizedDescription)")
        }
    }

    public func openFilePickerForBeat(_ beat: StoryBeat) {
        let panel = NSOpenPanel()
        panel.title = "Place Images into '\(beat.title)'"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .folder]
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            dropExternalFiles(panel.urls, ontoBeat: beat)
        }
    }

    public func dropExternalFiles(_ urls: [URL], ontoBeat beat: StoryBeat) {
        guard !urls.isEmpty, let project = selectedProject else { return }
        guard activeBatchToken == nil, !isDroppingToBeat, !isImporting, !isCommitting else {
            showToast("Another batch operation is already running.")
            return
        }
        isDroppingToBeat = true
        let (batchToken, cancelFlag) = beginBatchProgress(
            kind: .storyBeatDrop,
            title: "Placing Images in '\(beat.title)'",
            initialPhase: includeSubfoldersOnImport ? "Scanning folders & subfolders…" : "Scanning dropped files…",
            initialTotal: 0
        )

        let includeSubfolders = includeSubfoldersOnImport
        let vaultRoot = projectVaultDirectory(for: project)
        let shouldRename = autoRenameOnCommit
        let shouldEmbed = autoEmbedMetadataOnCommit
        let repo = repository
        let charList = characters
        let chapter = storyChapters.first(where: { $0.id == beat.chapterId })
            ?? StoryChapter(id: beat.chapterId, projectId: project.id, title: "Chapter", sortOrder: 0)
        let publishDropProgress: @Sendable (Int, Int, String, Int, Int, Int, Int) -> Void = { [weak self] sProc, totalCount, filename, sPlaced, sLinked, sConflicts, sFailed in
            Task { @MainActor in
                guard let self, self.activeBatchToken == batchToken else { return }
                let cancelling = self.batchProgress?.isCancelling == true
                self.batchProgress?.processedCount = sProc
                self.batchProgress?.currentFilename = filename
                self.batchProgress?.phaseText = cancelling
                    ? "Stopping safely after current file (\(sProc) / \(totalCount))…"
                    : "Placing \(sProc) / \(totalCount)"
                self.batchProgress?.statPills = [
                    BatchProgressStat(id: "placed", label: "Placed", value: "\(sPlaced)", tone: sPlaced > 0 ? .success : .neutral),
                    BatchProgressStat(id: "linked", label: "Vault Linked", value: "\(sLinked)", tone: sLinked > 0 ? .accent : .neutral),
                    BatchProgressStat(id: "conflicts", label: "Conflicts", value: "\(sConflicts)", tone: sConflicts > 0 ? .warning : .neutral),
                    BatchProgressStat(id: "failed", label: "Failed", value: "\(sFailed)", tone: sFailed > 0 ? .warning : .neutral)
                ]
            }
        }

        Task {
            let discovery = await Task.detached(priority: .userInitiated) {
                BatchImportEngine.collectImageURLs(
                    from: urls,
                    excludingPaths: [],
                    includeSubfolders: includeSubfolders
                )
            }.value

            if cancelFlag.isCancelled {
                isDroppingToBeat = false
                endBatchProgress(for: batchToken)
                showToast("Beat placement cancelled.")
                return
            }

            guard !discovery.urls.isEmpty else {
                isDroppingToBeat = false
                endBatchProgress(for: batchToken)
                showToast("No PNG/JPG/WebP images found in drop.")
                return
            }

            let discovered = discovery.urls
            let total = discovered.count
            let foldersText = "\(discovery.folderCount) folder\(discovery.folderCount == 1 ? "" : "s")"
            if activeBatchToken == batchToken {
                batchProgress?.totalCount = total
                batchProgress?.folderCount = discovery.folderCount
                batchProgress?.phaseText = "Found \(total) image\(total == 1 ? "" : "s") across \(foldersText)"
                if total >= 10 {
                    batchOverlayRevealTask?.cancel()
                    batchOverlayRevealTask = nil
                    batchProgress?.isOverlayVisible = true
                }
            }

            let outcome = await Task.detached(priority: .userInitiated) {
                () -> (placedNew: Int, linkedVault: Int, alreadyInBeat: Int, conflicts: [StoryPlacementConflict], failed: Int, wasCancelled: Bool) in
                let fm = FileManager.default
                var placedNew = 0
                var linkedVault = 0
                var alreadyInBeat = 0
                var conflicts: [StoryPlacementConflict] = []
                var failed = 0
                var processed = 0
                var lastEmit = Date().timeIntervalSinceReferenceDate

                func emitProgress(filename: String, force: Bool = false) {
                    let now = Date().timeIntervalSinceReferenceDate
                    guard force || processed == 1 || processed >= total || (now - lastEmit) >= 0.05 else { return }
                    lastEmit = now
                    publishDropProgress(processed, total, filename, placedNew, linkedVault, conflicts.count, failed)
                }

                for fileURL in discovered {
                    if cancelFlag.isCancelled { break }
                    let sha = (try? ImageIntegrityEngine.computeFileSHA256(url: fileURL)) ?? ""
                    let fp = ImageIntegrityEngine.computePixelFingerprint(url: fileURL)
                    let meta = ImageIntegrityEngine.extractMetadata(from: fileURL)

                    if let existing = try? repo.findExistingAsset(
                        embeddedId: meta.embeddedMeta?.id,
                        sha256: sha,
                        pixelHash: fp.pixelHash,
                        projectId: project.id
                    ) {
                        let locs = (try? repo.placementLocations(forAssetId: existing.id, inProjectId: project.id)) ?? []
                        if locs.contains(where: { $0.beatId == beat.id }) {
                            alreadyInBeat += 1
                        } else if !locs.isEmpty {
                            conflicts.append(
                                StoryPlacementConflict(
                                    asset: existing,
                                    targetBeat: beat,
                                    targetChapter: chapter,
                                    existingLocations: locs
                                )
                            )
                        } else {
                            do {
                                _ = try repo.addPlacement(beatId: beat.id, assetId: existing.id)
                                linkedVault += 1
                            } catch {
                                failed += 1
                            }
                        }
                        processed += 1
                        emitProgress(filename: fileURL.lastPathComponent)
                        continue
                    }

                    // Brand-new image -> auto-ingest into Managed Vault + link into Beat
                    let embeddedChar = meta.embeddedMeta?.character.flatMap { cname in
                        charList.first(where: { $0.name.caseInsensitiveCompare(cname) == .orderedSame })
                    }
                    let folderSlug = embeddedChar.map { ImageIntegrityEngine.slugify($0.name) }
                        .flatMap { $0.isEmpty ? nil : $0 } ?? "_Inbox"
                    let targetDir = vaultRoot.appendingPathComponent(folderSlug, isDirectory: true)
                    try? fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

                    let assetId = UUID().uuidString
                    let shortId = String(assetId.prefix(4)).lowercased()
                    let ext = fileURL.pathExtension.isEmpty ? "png" : fileURL.pathExtension.lowercased()
                    let tags = (meta.embeddedMeta?.tags ?? []).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

                    let desiredName = shouldRename
                        ? ImageIntegrityEngine.buildCleanFilename(
                            characterName: embeddedChar?.name,
                            tags: tags,
                            shortId: shortId,
                            ext: ext
                        )
                        : fileURL.lastPathComponent
                    let destURL = Self.uniqueDestinationURL(in: targetDir, filename: desiredName)

                    do {
                        try fm.copyItem(at: fileURL, to: destURL)
                        if shouldEmbed {
                            let payload = EmbeddedOmniVaultMetadata(
                                id: assetId,
                                character: embeddedChar?.name,
                                tags: tags,
                                pixelHash: fp.pixelHash
                            )
                            _ = ImageIntegrityEngine.embedMetadata(into: destURL, payload: payload)
                        }
                        let currentSha = (try? ImageIntegrityEngine.computeFileSHA256(url: destURL)) ?? sha
                        let finalSize = (try? fm.attributesOfItem(atPath: destURL.path)[.size] as? NSNumber)?.int64Value ?? fp.fileSize

                        let newAsset = VaultAsset(
                            id: assetId,
                            shortId: shortId,
                            filename: destURL.lastPathComponent,
                            filePath: destURL.path,
                            originalFilename: fileURL.lastPathComponent,
                            originalSha256: sha,
                            currentSha256: currentSha,
                            pixelHash: fp.pixelHash,
                            dhash: fp.dhash,
                            width: fp.width,
                            height: fp.height,
                            fileSize: finalSize,
                            fileExtension: ext,
                            characterId: embeddedChar?.id,
                            projectId: project.id,
                            storyChapter: nil,
                            rating: 0,
                            prompt: meta.prompt,
                            negativePrompt: meta.negativePrompt,
                            modelName: meta.modelName,
                            seed: meta.seed,
                            sourceTool: meta.sourceTool,
                            tags: tags
                        )
                        try repo.insertAsset(newAsset)
                        _ = try repo.addPlacement(beatId: beat.id, assetId: newAsset.id)
                        placedNew += 1
                    } catch {
                        failed += 1
                    }

                    processed += 1
                    emitProgress(filename: fileURL.lastPathComponent)
                }

                emitProgress(filename: "", force: true)
                return (placedNew, linkedVault, alreadyInBeat, conflicts, failed, cancelFlag.isCancelled)
            }.value

            isDroppingToBeat = false
            endBatchProgress(for: batchToken)
            reloadAll()
            storyConflictQueue.append(contentsOf: outcome.conflicts)

            var msgs: [String] = []
            if outcome.wasCancelled { msgs.append("Beat drop cancelled") }
            if outcome.placedNew > 0 { msgs.append("\(outcome.placedNew) ingested into Vault & placed") }
            if outcome.linkedVault > 0 { msgs.append("\(outcome.linkedVault) recognized from Vault & placed") }
            if outcome.alreadyInBeat > 0 { msgs.append("\(outcome.alreadyInBeat) already in Beat") }
            if !outcome.conflicts.isEmpty { msgs.append("\(outcome.conflicts.count) conflict(s) awaiting choice") }
            if outcome.failed > 0 { msgs.append("\(outcome.failed) failed") }
            if !msgs.isEmpty {
                showToast(msgs.joined(separator: " · "))
            }
        }
    }

    public func movePlacement(_ placement: StoryPlacement, delta: Int) {
        var list = placements(forBeatId: placement.beatId)
        guard let idx = list.firstIndex(where: { $0.id == placement.id }) else { return }
        let targetIdx = idx + delta
        guard list.indices.contains(targetIdx) else { return }
        list.swapAt(idx, targetIdx)
        do {
            try repository.reorderPlacements(beatId: placement.beatId, orderedIds: list.map(\.id))
            reloadStory()
        } catch {
            showToast("Reorder error: \(error.localizedDescription)")
        }
    }

    public func removePlacement(_ placement: StoryPlacement) {
        do {
            try repository.removePlacement(id: placement.id)
            if selectedPlacementId == placement.id { selectedPlacementId = nil }
            reloadAll()
            showToast("Removed from Beat (image remains safe in Vault).")
        } catch {
            showToast("Remove error: \(error.localizedDescription)")
        }
    }

    public func updatePlacementNotes(placementId: String, notes: String) {
        if let idx = storyPlacements.firstIndex(where: { $0.id == placementId }),
           storyPlacements[idx].notes == notes {
            return
        }
        do {
            try repository.updatePlacementNotes(placementId: placementId, notes: notes)
            if let idx = storyPlacements.firstIndex(where: { $0.id == placementId }) {
                storyPlacements[idx].notes = notes
            }
        } catch {
            showToast("Notes save error: \(error.localizedDescription)")
        }
    }

    public func renderedChapterScript(for chapter: StoryChapter) -> String {
        let chIdx = storyChapters.firstIndex(where: { $0.id == chapter.id }) ?? 0
        let pages = orderedStoryPages.filter { $0.chapter.id == chapter.id }
        return StoryChapterScriptExporter.renderChapterScript(
            chapter: chapter,
            chapterNumber: chIdx + 1,
            pages: pages
        )
    }

    public func copyChapterScriptToClipboard(_ chapter: StoryChapter) {
        let text = renderedChapterScript(for: chapter)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("Copied '\(chapter.title)' script for Affinity.")
    }

    public func exportChapterScriptToTxt(_ chapter: StoryChapter) {
        let chIdx = storyChapters.firstIndex(where: { $0.id == chapter.id }) ?? 0
        let slug = ImageIntegrityEngine.slugify(chapter.title)
        let defaultName = String(format: "%02d_%@_script.txt", chIdx + 1, slug.isEmpty ? "chapter" : slug)

        let panel = NSSavePanel()
        panel.title = "Export Chapter Dialogue & Notes"
        panel.nameFieldStringValue = defaultName
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let destURL = panel.url else { return }

        let text = renderedChapterScript(for: chapter)
        do {
            try text.write(to: destURL, atomically: true, encoding: .utf8)
            showToast("Saved '\(destURL.lastPathComponent)'.")
        } catch {
            showToast("Script export error: \(error.localizedDescription)")
        }
    }
}
