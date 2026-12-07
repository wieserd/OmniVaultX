import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
public final class SceneLabStore: ObservableObject {
    public unowned let vaultStore: VaultStore
    public var repository: VaultRepository { vaultStore.repository }

    // MARK: - Persisted State

    @Published public var projects: [SLProject] = []
    @Published public var selectedProjectId: String? = nil
    @Published public var elements: [SLStoryElement] = []
    @Published public var relationships: [SLRelationship] = []
    @Published public var dismissedIssueKeys: Set<String> = []

    // MARK: - Brainstorm & Inspector State

    @Published public var selectedElementId: String? = nil
    @Published public var focusedBranchRootId: String? = nil
    @Published public var suggestions: [SLSuggestionCandidate] = []
    @Published public var lastEngineName: String = "Rule + Association Engine (Local Offline)"
    @Published public var lastAnalysisAmbiguities: [String] = []
    @Published public var lastAnalysisMissingNotes: [String] = []
    @Published public var isGenerating: Bool = false

    @Published public var generationMode: SLGenerationMode = .logicalContinuation
    @Published public var generationControls: SLGenerationControls = .balanced
    @Published public var outlineOrganization: SLOutlineOrganization = .chronological

    // MARK: - Pools, Premise Roulette & History State

    @Published public var poolOverrides: [SLPoolItem] = []
    @Published public var rouletteInput: String = ""
    @Published public var rouletteMode: SLPremiseMode = .randomEverything
    @Published public var rouletteOutputType: SLPremiseOutputType = .shortParagraph
    @Published public var rouletteControls: SLPremiseControls = .normal
    @Published public var activePremises: [SLPremiseRecord] = []
    @Published public var savedPremises: [SLPremiseRecord] = []
    @Published public var sceneSkeletonPreset: SLSceneBeatPreset = .nine
    @Published public var sceneSkeletonBeats: [SLSceneSkeletonBeat] = []
    @Published public var sequenceChainSteps: [SLSequenceChainStep] = []
    @Published public var generationHistory: [SLGenerationRecord] = []
    @Published public var recentPoolIdsUsed: Set<String> = []
    @Published public var recentTemplateIdsUsed: Set<String> = []
    @Published public var selectedPoolCategory: SLPoolCategory = .factoryLocation

    // MARK: - Search & Filters

    @Published public var searchQuery: String = ""
    @Published public var filterType: SLElementType? = nil
    @Published public var filterStatus: SLBranchStatus? = nil
    @Published public var filterUnresolvedOnly: Bool = false
    @Published public var showDismissedIssues: Bool = false

    private static let selectedProjectPrefKey = "omnivaultx.scenelab.selectedProjectId"

    public init(vaultStore: VaultStore) {
        self.vaultStore = vaultStore
        self.selectedProjectId = UserDefaults.standard.string(forKey: Self.selectedProjectPrefKey)
        reloadAll()
    }

    // MARK: - Computed Helpers

    public var selectedProject: SLProject? {
        guard let selectedProjectId else { return projects.first }
        return projects.first(where: { $0.id == selectedProjectId }) ?? projects.first
    }

    public var selectedElement: SLStoryElement? {
        guard let selectedElementId else { return nil }
        return elements.first(where: { $0.id == selectedElementId })
    }

    public var focusedBranchRoot: SLStoryElement? {
        guard let focusedBranchRootId else { return nil }
        return elements.first(where: { $0.id == focusedBranchRootId })
    }

    public var outlineElements: [SLStoryElement] {
        elements
            .filter { $0.isInOutline && $0.status != .rejected }
            .sorted { lhs, rhs in
                if lhs.outlineOrder != rhs.outlineOrder { return lhs.outlineOrder < rhs.outlineOrder }
                return lhs.createdAt < rhs.createdAt
            }
    }

    public var allPoolItems: [SLPoolItem] {
        SLBuiltInPools.mergedCatalog(customAndOverrides: poolOverrides)
    }

    public var continuitySnapshot: SLContinuitySnapshot {
        SLLogicChecker.buildContinuitySnapshot(elements: elements, relationships: relationships)
    }

    public var allLogicIssues: [SLLogicIssue] {
        guard let project = selectedProject else { return [] }
        return SLLogicChecker.inspect(project: project, elements: elements, relationships: relationships)
    }

    public var visibleLogicIssues: [SLLogicIssue] {
        let all = allLogicIssues
        if showDismissedIssues { return all }
        return all.filter { !dismissedIssueKeys.contains($0.id) }
    }

    public var activeIssueCount: Int {
        allLogicIssues.filter { !dismissedIssueKeys.contains($0.id) }.count
    }

    public func childCount(of parentId: String) -> Int {
        elements.filter { $0.parentId == parentId }.count
    }

    public func breadcrumbs(for elementId: String?) -> [SLStoryElement] {
        var chain: [SLStoryElement] = []
        var visited: Set<String> = []
        var cursorId = elementId
        while let id = cursorId, !visited.contains(id),
              let el = elements.first(where: { $0.id == id }) {
            visited.insert(id)
            chain.insert(el, at: 0)
            cursorId = el.parentId
        }
        return chain
    }

    public func relationships(for elementId: String) -> [SLRelationship] {
        relationships.filter { $0.sourceElementId == elementId || $0.targetElementId == elementId }
    }

    // MARK: - Reloading

    public func reloadAll() {
        do {
            projects = try repository.fetchSceneLabProjects(includeArchived: true)
            if selectedProjectId == nil || !projects.contains(where: { $0.id == selectedProjectId }) {
                selectedProjectId = projects.first(where: { !$0.isArchived })?.id ?? projects.first?.id
            }
            if let pid = selectedProjectId {
                UserDefaults.standard.set(pid, forKey: Self.selectedProjectPrefKey)
            }
            poolOverrides = (try? repository.fetchSceneLabPoolOverrides()) ?? []
            savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? []
            if activePremises.isEmpty {
                activePremises = savedPremises.filter { !$0.isRejected && !$0.isSaved }.prefix(4).map { $0 }
            }
            reloadProjectContents()
        } catch {
            vaultStore.showToast("SceneLab load error: \(error.localizedDescription)")
        }
    }

    public func reloadProjectContents() {
        guard let projectId = selectedProject?.id else {
            elements = []
            relationships = []
            dismissedIssueKeys = []
            selectedElementId = nil
            focusedBranchRootId = nil
            suggestions = []
            return
        }
        do {
            elements = try repository.fetchSceneLabElements(projectId: projectId)
            relationships = try repository.fetchSceneLabRelationships(projectId: projectId)
            dismissedIssueKeys = try repository.fetchSceneLabDismissedIssues(projectId: projectId)
            generationHistory = (try? repository.fetchSceneLabGenerationRecords(projectId: projectId, limit: 200)) ?? []
            if let sel = selectedElementId, !elements.contains(where: { $0.id == sel }) {
                selectedElementId = nil
            }
            if let focus = focusedBranchRootId, !elements.contains(where: { $0.id == focus }) {
                focusedBranchRootId = nil
            }
        } catch {
            vaultStore.showToast("SceneLab project load error: \(error.localizedDescription)")
        }
    }

    public func selectProject(_ project: SLProject) {
        selectedProjectId = project.id
        UserDefaults.standard.set(project.id, forKey: Self.selectedProjectPrefKey)
        selectedElementId = nil
        focusedBranchRootId = nil
        suggestions = []
        lastAnalysisAmbiguities = []
        lastAnalysisMissingNotes = []
        reloadProjectContents()
    }

    // MARK: - Project Actions

    @discardableResult
    public func createProject(
        title: String,
        description: String = "",
        genre: String = "",
        initialIdeas: String = "",
        projectRules: String = "",
        autoAnalyze: Bool = true
    ) -> SLProject? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmed.isEmpty ? "Untitled Story" : trimmed
        do {
            let project = try repository.createSceneLabProject(
                title: finalTitle,
                description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                genre: genre.trimmingCharacters(in: .whitespacesAndNewlines),
                initialIdeas: initialIdeas,
                projectRules: projectRules
            )
            selectedProjectId = project.id
            reloadAll()
            if autoAnalyze && !initialIdeas.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                analyzeInitialIdeas(silentToast: true)
            }
            vaultStore.showToast("Created SceneLab project '\(project.title)'.")
            return project
        } catch {
            vaultStore.showToast("Create project error: \(error.localizedDescription)")
            return nil
        }
    }

    public func createProject(fromTemplate template: SLStarterTemplate, customTitle: String? = nil) {
        let title = (customTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? customTitle!.trimmingCharacters(in: .whitespacesAndNewlines)
            : (template.id == "blank" ? "New Story Project" : "\(template.title) Story")
        _ = createProject(
            title: title,
            description: template.subtitle,
            genre: template.genreHint,
            initialIdeas: template.starterPrompt,
            projectRules: template.starterRules,
            autoAnalyze: !template.starterPrompt.isEmpty
        )
    }

    public func loadFactoryExampleProject() {
        let prompt = "Futuristic factory. Anthro swine characters. Large industrial breeding machine. Tubes connected to different machinery. Cable motifs resembling tentacles. Feeding room. Egg production room. The protagonist gets pulled deeper into the factory."
        _ = createProject(
            title: "Factory Study",
            description: "Text-first expansion example using industrial rooms, mechanisms, and motifs.",
            genre: "Speculative / Industrial",
            initialIdeas: prompt,
            projectRules: "Preserve physical room links; track tubing motif across rooms.",
            autoAnalyze: true
        )
    }

    public func updateProject(_ project: SLProject, silent: Bool = false) {
        do {
            try repository.updateSceneLabProject(project)
            reloadAll()
            if !silent {
                vaultStore.showToast("Saved '\(project.title)'.")
            }
        } catch {
            vaultStore.showToast("Project save error: \(error.localizedDescription)")
        }
    }

    public func duplicateProject(_ project: SLProject) {
        do {
            let copy = try repository.duplicateSceneLabProject(id: project.id)
            selectedProjectId = copy.id
            reloadAll()
            vaultStore.showToast("Duplicated '\(project.title)'.")
        } catch {
            vaultStore.showToast("Duplicate error: \(error.localizedDescription)")
        }
    }

    public func toggleArchiveProject(_ project: SLProject) {
        var updated = project
        updated.isArchived.toggle()
        updateProject(updated, silent: true)
        vaultStore.showToast(updated.isArchived ? "Archived '\(updated.title)'." : "Restored '\(updated.title)'.")
    }

    public func deleteProject(_ project: SLProject) {
        do {
            try repository.deleteSceneLabProject(id: project.id)
            if selectedProjectId == project.id {
                selectedProjectId = nil
                selectedElementId = nil
                focusedBranchRootId = nil
                suggestions = []
            }
            reloadAll()
            vaultStore.showToast("Deleted SceneLab project '\(project.title)'.")
        } catch {
            vaultStore.showToast("Delete error: \(error.localizedDescription)")
        }
    }

    // MARK: - Free-Form Input Analysis

    public func analyzeInitialIdeas(silentToast: Bool = false) {
        guard let project = selectedProject else { return }
        let analysis = SLInputAnalyzer.analyze(
            rawText: project.initialIdeas,
            projectId: project.id,
            existingElements: elements
        )
        do {
            for el in analysis.extractedElements {
                try repository.createSceneLabElement(el)
            }
            for rel in analysis.inferredRelationships {
                try repository.createSceneLabRelationship(rel)
            }
            lastAnalysisAmbiguities = analysis.ambiguities
            lastAnalysisMissingNotes = analysis.missingInfoNotes
            reloadProjectContents()
            if selectedElementId == nil {
                selectedElementId = elements.first?.id
            }
            if !silentToast {
                vaultStore.showToast("Extracted \(analysis.extractedElements.count) element(s) & \(analysis.inferredRelationships.count) link(s).")
            }
        } catch {
            vaultStore.showToast("Analyze error: \(error.localizedDescription)")
        }
    }

    // MARK: - Elements & Branches

    @discardableResult
    public func addManualElement(
        name: String,
        type: SLElementType = .concept,
        description: String = "",
        parentId: String? = nil,
        status: SLBranchStatus = .unresolved,
        addToOutline: Bool = false,
        outlineSection: String? = nil
    ) -> SLStoryElement? {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, let project = selectedProject else { return nil }
        let nextOrder = (outlineElements.map(\.outlineOrder).max() ?? -1) + 1
        let section = outlineSection ?? outlineOrganization.defaultSections.first ?? "Main Sequence"
        let element = SLStoryElement(
            projectId: project.id,
            name: cleanName,
            type: type,
            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
            parentId: parentId,
            source: .userCreated,
            status: addToOutline && status == .unresolved ? .accepted : status,
            isInOutline: addToOutline,
            outlineOrder: addToOutline ? nextOrder : 0,
            outlineSection: section
        )
        do {
            try repository.createSceneLabElement(element)
            reloadProjectContents()
            selectedElementId = element.id
            vaultStore.showToast("Added \(type.displayName.lowercased()) '\(element.name)'.")
            return element
        } catch {
            vaultStore.showToast("Add element error: \(error.localizedDescription)")
            return nil
        }
    }

    public func updateElement(_ element: SLStoryElement, markEdited: Bool = false, silent: Bool = false) {
        var toSave = element
        if markEdited && toSave.source == .generated {
            toSave.source = .userEdited
            if toSave.status == .suggested {
                toSave.status = .modified
            }
        }
        do {
            try repository.updateSceneLabElement(toSave)
            reloadProjectContents()
            if !silent {
                vaultStore.showToast("Saved '\(toSave.name)'.")
            }
        } catch {
            vaultStore.showToast("Element save error: \(error.localizedDescription)")
        }
    }

    public func setElementStatus(_ element: SLStoryElement, status: SLBranchStatus) {
        var updated = element
        updated.status = status
        if status == .rejected {
            updated.isInOutline = false
        }
        updateElement(updated, silent: true)
    }

    public func toggleElementInOutline(_ element: SLStoryElement) {
        var updated = element
        updated.isInOutline.toggle()
        if updated.isInOutline {
            updated.outlineOrder = (outlineElements.map(\.outlineOrder).max() ?? -1) + 1
            if updated.outlineSection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updated.outlineSection = outlineOrganization.defaultSections.first ?? "Main Sequence"
            }
            if updated.status == .unresolved || updated.status == .suggested {
                updated.status = .accepted
            }
        }
        updateElement(updated, silent: true)
        vaultStore.showToast(updated.isInOutline ? "Added '\(updated.name)' to Outline." : "Removed '\(updated.name)' from Outline.")
    }

    public func moveOutlineElement(_ element: SLStoryElement, delta: Int) {
        guard let project = selectedProject else { return }
        var ordered = outlineElements.map(\.id)
        guard let idx = ordered.firstIndex(of: element.id) else { return }
        let targetIdx = idx + delta
        guard ordered.indices.contains(targetIdx), targetIdx != idx else { return }
        let moved = ordered.remove(at: idx)
        ordered.insert(moved, at: targetIdx)
        do {
            try repository.reorderSceneLabOutline(projectId: project.id, orderedElementIds: ordered)
            reloadProjectContents()
        } catch {
            vaultStore.showToast("Reorder error: \(error.localizedDescription)")
        }
    }

    public func deleteElement(_ element: SLStoryElement) {
        do {
            try repository.deleteSceneLabElement(id: element.id, cascadeChildren: false)
            if selectedElementId == element.id {
                selectedElementId = element.parentId
            }
            if focusedBranchRootId == element.id {
                focusedBranchRootId = element.parentId
            }
            reloadProjectContents()
            vaultStore.showToast("Removed '\(element.name)'.")
        } catch {
            vaultStore.showToast("Remove error: \(error.localizedDescription)")
        }
    }

    // MARK: - Generation & Branching Actions

    public func generateSuggestions(for target: SLStoryElement? = nil, modeOverride: SLGenerationMode? = nil) {
        guard let project = selectedProject else { return }
        let anchor = target ?? selectedElement
        if let anchor {
            selectedElementId = anchor.id
        }
        if let modeOverride {
            generationMode = modeOverride
        }
        let activeMode = generationMode
        let controls = generationControls
        let snapshotElements = elements
        let snapshotRelationships = relationships
        let currentPools = allPoolItems
        let recentNormTitles = Set(generationHistory.prefix(30).map { SLTextSimilarity.normalize($0.outputTitle) })

        isGenerating = true
        Task {
            let request = SLGenerationRequest(
                project: project,
                targetElement: anchor,
                allElements: snapshotElements,
                relationships: snapshotRelationships,
                mode: activeMode,
                controls: controls,
                pools: currentPools,
                recentTitles: recentNormTitles
            )
            let result = await SLGenerationPipeline.generate(request: request)
            self.suggestions = result.candidates
            self.lastEngineName = result.engineName
            self.isGenerating = false

            let inputLabel = anchor?.name ?? project.title
            for cand in result.candidates.prefix(4) {
                let rec = SLGenerationRecord(
                    projectId: project.id,
                    engineSource: "StructureBuilder",
                    modeName: activeMode.displayName,
                    inputSummary: inputLabel,
                    outputTitle: cand.title,
                    outputDetail: cand.detail
                )
                try? self.repository.upsertSceneLabGenerationRecord(rec)
            }
            self.generationHistory = (try? self.repository.fetchSceneLabGenerationRecords(projectId: project.id, limit: 200)) ?? self.generationHistory
        }
    }

    public func acceptSuggestion(
        _ candidate: SLSuggestionCandidate,
        customTitle: String? = nil,
        customDetail: String? = nil,
        addToOutline: Bool = false,
        expandImmediately: Bool = false
    ) {
        guard let project = selectedProject else { return }
        let finalTitle = (customTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? customTitle!.trimmingCharacters(in: .whitespacesAndNewlines)
            : candidate.title
        let finalDetail = customDetail ?? candidate.detail
        let isEdited = finalTitle != candidate.title || finalDetail != candidate.detail
        let parentId = selectedElementId ?? focusedBranchRootId
        let nextOrder = (outlineElements.map(\.outlineOrder).max() ?? -1) + 1

        let newElement = SLStoryElement(
            projectId: project.id,
            name: finalTitle,
            type: candidate.suggestedType,
            description: finalDetail,
            parentId: parentId,
            source: isEdited ? .userEdited : .generated,
            status: .accepted,
            generationMode: candidate.mode.rawValue,
            isInOutline: addToOutline,
            outlineOrder: addToOutline ? nextOrder : 0,
            outlineSection: outlineOrganization.defaultSections.first ?? "Main Sequence"
        )

        do {
            try repository.createSceneLabElement(newElement)
            if let parentId {
                let rel = SLRelationship(
                    projectId: project.id,
                    sourceElementId: newElement.id,
                    targetElementId: parentId,
                    type: candidate.suggestedRelation,
                    note: candidate.mode.displayName
                )
                try repository.createSceneLabRelationship(rel)
            }
            suggestions.removeAll { $0.id == candidate.id }
            reloadProjectContents()
            selectedElementId = newElement.id
            if expandImmediately {
                generateSuggestions(for: newElement)
            } else {
                vaultStore.showToast(addToOutline ? "Accepted '\(newElement.name)' & added to Outline." : "Accepted '\(newElement.name)'.")
            }
        } catch {
            vaultStore.showToast("Accept error: \(error.localizedDescription)")
        }
    }

    public func rejectSuggestion(_ candidate: SLSuggestionCandidate) {
        guard let project = selectedProject else { return }
        let rejected = SLStoryElement(
            projectId: project.id,
            name: candidate.title,
            type: candidate.suggestedType,
            description: candidate.detail,
            parentId: selectedElementId,
            source: .generated,
            status: .rejected,
            generationMode: candidate.mode.rawValue
        )
        do {
            try repository.createSceneLabElement(rejected)
            suggestions.removeAll { $0.id == candidate.id }
            reloadProjectContents()
            vaultStore.showToast("Rejected — will not be repeatedly suggested.")
        } catch {
            vaultStore.showToast("Reject error: \(error.localizedDescription)")
        }
    }

    // MARK: - Relationships & Logic Checker Actions

    public func addRelationship(
        sourceId: String,
        targetId: String,
        type: SLRelationshipType,
        customLabel: String = "",
        note: String = ""
    ) {
        guard let project = selectedProject, sourceId != targetId else { return }
        let rel = SLRelationship(
            projectId: project.id,
            sourceElementId: sourceId,
            targetElementId: targetId,
            type: type,
            customLabel: customLabel,
            note: note
        )
        do {
            try repository.createSceneLabRelationship(rel)
            reloadProjectContents()
            vaultStore.showToast("Relationship linked.")
        } catch {
            vaultStore.showToast("Link error: \(error.localizedDescription)")
        }
    }

    public func deleteRelationship(_ rel: SLRelationship) {
        do {
            try repository.deleteSceneLabRelationship(id: rel.id)
            reloadProjectContents()
        } catch {
            vaultStore.showToast("Delete link error: \(error.localizedDescription)")
        }
    }

    public func dismissLogicIssue(_ issue: SLLogicIssue) {
        guard let project = selectedProject else { return }
        do {
            try repository.setSceneLabIssueDismissed(projectId: project.id, issueKey: issue.id, dismissed: true)
            dismissedIssueKeys.insert(issue.id)
        } catch {
            vaultStore.showToast("Dismiss error: \(error.localizedDescription)")
        }
    }

    public func restoreDismissedIssues() {
        guard let project = selectedProject else { return }
        do {
            for key in dismissedIssueKeys {
                try repository.setSceneLabIssueDismissed(projectId: project.id, issueKey: key, dismissed: false)
            }
            dismissedIssueKeys.removeAll()
        } catch {
            vaultStore.showToast("Restore error: \(error.localizedDescription)")
        }
    }

    public func addSuggestedStepFromIssue(_ issue: SLLogicIssue, step: String) {
        _ = addManualElement(
            name: step,
            type: .scene,
            description: "From Story Logic observation: \(issue.title)",
            parentId: issue.relatedElementIds.first,
            status: .unresolved,
            addToOutline: false
        )
    }

    // MARK: - Export, Import & Bridge to Story Board

    public func exportCurrentProject(format: String) {
        guard let project = selectedProject else { return }
        let panel = NSSavePanel()
        let slug = project.title
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let safeBase = slug.isEmpty ? "scenelab-story" : slug

        switch format {
        case "markdown":
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
            panel.nameFieldStringValue = "\(safeBase).md"
        case "txt":
            panel.allowedContentTypes = [.plainText]
            panel.nameFieldStringValue = "\(safeBase).txt"
        default:
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "\(safeBase).scenelab.json"
        }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            switch format {
            case "markdown":
                let text = SLExportEngine.renderMarkdown(project: project, elements: elements, relationships: relationships)
                try text.write(to: url, atomically: true, encoding: .utf8)
            case "txt":
                let text = SLExportEngine.renderPlainText(project: project, elements: elements, relationships: relationships)
                try text.write(to: url, atomically: true, encoding: .utf8)
            default:
                let data = try SLExportEngine.encodeJSON(project: project, elements: elements, relationships: relationships)
                try data.write(to: url, options: .atomic)
            }
            vaultStore.showToast("Exported '\(url.lastPathComponent)'.")
        } catch {
            vaultStore.showToast("Export error: \(error.localizedDescription)")
        }
    }

    public func importProjectFromDisk() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [
            .json,
            .plainText,
            UTType(filenameExtension: "md") ?? .plainText
        ]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            if url.pathExtension.lowercased() == "json",
               let bundle = try? SLExportEngine.decodeJSON(data) {
                let imported = try repository.importSceneLabBundle(bundle)
                selectedProjectId = imported.id
                reloadAll()
                vaultStore.showToast("Imported SceneLab bundle '\(imported.title)'.")
            } else {
                let text = String(decoding: data, as: UTF8.self)
                let name = url.deletingPathExtension().lastPathComponent
                _ = createProject(
                    title: name.isEmpty ? "Imported Text Story" : name,
                    description: "Imported as initial brainstorming material from \(url.lastPathComponent).",
                    initialIdeas: text,
                    autoAnalyze: true
                )
            }
        } catch {
            vaultStore.showToast("Import error: \(error.localizedDescription)")
        }
    }

    public func sendOutlineToStoryBoard() {
        guard let slProj = selectedProject else { return }
        guard let studioProject = vaultStore.selectedProject else {
            vaultStore.showToast("Select a target OmniVaultX project first.")
            return
        }
        let items = outlineElements
        guard !items.isEmpty else {
            vaultStore.showToast("Add accepted items to the Outline before sending to Story Board.")
            return
        }

        let sectionsInOrder: [String] = items.reduce(into: []) { acc, item in
            let sec = item.outlineSection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Main Sequence"
                : item.outlineSection
            if !acc.contains(sec) { acc.append(sec) }
        }

        do {
            var beatCount = 0
            for sec in sectionsInOrder {
                let secItems = items.filter {
                    ($0.outlineSection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Main Sequence" : $0.outlineSection) == sec
                }
                let chapterTitle = "\(slProj.title) — \(sec)"
                let chapter = try repository.createChapter(
                    projectId: studioProject.id,
                    title: chapterTitle,
                    colorHex: "#7C3AED",
                    purpose: slProj.description,
                    targetPages: max(2, secItems.count * 2),
                    includeStarterBeat: false
                )
                for item in secItems {
                    let noteParts = [item.description, item.notes]
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    _ = try repository.createBeat(
                        chapterId: chapter.id,
                        title: item.name,
                        description: noteParts.joined(separator: "\n"),
                        targetPages: 2
                    )
                    beatCount += 1
                }
            }
            vaultStore.reloadStory()
            vaultStore.showToast("Sent \(sectionsInOrder.count) chapter(s) & \(beatCount) beat(s) to Story Board.")
        } catch {
            vaultStore.showToast("Story Board export error: \(error.localizedDescription)")
        }
    }

    // MARK: - Premise Roulette (Engine 01) Actions

    public func rollPremises(baseSeed: UInt64? = nil) {
        let rolled = SLPremiseRouletteEngine.generate(
            inputText: rouletteInput,
            projectContext: selectedProject,
            mode: rouletteMode,
            outputType: rouletteOutputType,
            controls: rouletteControls,
            pools: allPoolItems,
            recentPoolIds: recentPoolIdsUsed,
            recentTemplateIds: recentTemplateIdsUsed,
            baseSeed: baseSeed
        )
        activePremises = rolled
        for rec in rolled {
            recentPoolIdsUsed.formUnion(rec.componentPoolIds)
            recentTemplateIdsUsed.insert(rec.templateId)
            try? repository.upsertSceneLabPremiseRecord(rec)
            let genRec = SLGenerationRecord(
                projectId: selectedProject?.id,
                engineSource: "PremiseRoulette",
                modeName: rec.mode.displayName,
                inputSummary: rouletteInput.isEmpty ? "Zero-input spin" : rouletteInput,
                outputTitle: rec.outputType.displayName,
                outputDetail: rec.premiseText,
                seed: rec.seed
            )
            try? repository.upsertSceneLabGenerationRecord(genRec)
        }
        savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? savedPremises
        if let pid = selectedProject?.id {
            generationHistory = (try? repository.fetchSceneLabGenerationRecords(projectId: pid, limit: 200)) ?? generationHistory
        }
    }

    public func rerollPremise(_ record: SLPremiseRecord, onlySlot: SLPremiseSlot? = nil) {
        let updated = SLPremiseRouletteEngine.reroll(
            record: record,
            onlySlot: onlySlot,
            controls: rouletteControls,
            pools: allPoolItems,
            recentPoolIds: recentPoolIdsUsed
        )
        replacePremiseInMemoryAndDB(updated)
    }

    public func togglePremiseSlotLock(_ record: SLPremiseRecord, slot: SLPremiseSlot) {
        var updated = record
        if let idx = updated.lockedSlots.firstIndex(of: slot) {
            updated.lockedSlots.remove(at: idx)
        } else {
            updated.lockedSlots.append(slot)
        }
        replacePremiseInMemoryAndDB(updated)
    }

    public func refinePremise(_ record: SLPremiseRecord, refinement: SLPremiseRefinement) {
        let updated = SLPremiseRouletteEngine.refine(
            record: record,
            refinement: refinement,
            controls: rouletteControls,
            pools: allPoolItems
        )
        replacePremiseInMemoryAndDB(updated)
    }

    public func updatePremiseText(_ record: SLPremiseRecord, text: String) {
        var updated = record
        updated.premiseText = text
        replacePremiseInMemoryAndDB(updated)
    }

    public func togglePremiseFavorite(_ record: SLPremiseRecord) {
        var updated = record
        updated.isFavorite.toggle()
        if updated.isFavorite { updated.isSaved = true }
        replacePremiseInMemoryAndDB(updated)
    }

    public func savePremise(_ record: SLPremiseRecord) {
        var updated = record
        updated.isSaved = true
        replacePremiseInMemoryAndDB(updated)
        vaultStore.showToast("Saved premise to Favorites & Saved library.")
    }

    public func rejectPremise(_ record: SLPremiseRecord) {
        var updated = record
        updated.isRejected = true
        activePremises.removeAll { $0.id == record.id }
        try? repository.upsertSceneLabPremiseRecord(updated)
        savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? savedPremises
    }

    public func deletePremiseRecord(_ record: SLPremiseRecord) {
        activePremises.removeAll { $0.id == record.id }
        try? repository.deleteSceneLabPremiseRecord(id: record.id)
        savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? savedPremises
    }

    public func clearPremiseHistory(keepSavedAndFavorites: Bool = true) {
        try? repository.clearSceneLabPremiseHistory(keepSavedAndFavorites: keepSavedAndFavorites)
        if keepSavedAndFavorites {
            activePremises.removeAll { !$0.isSaved && !$0.isFavorite }
        } else {
            activePremises.removeAll()
        }
        recentPoolIdsUsed.removeAll()
        recentTemplateIdsUsed.removeAll()
        savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? []
        vaultStore.showToast("Cleared Premise Roulette history.")
    }

    public func copyPremiseToClipboard(_ record: SLPremiseRecord) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(record.premiseText, forType: .string)
        vaultStore.showToast("Copied premise to clipboard.")
    }

    public func exportPremise(_ record: SLPremiseRecord, format: String) {
        let panel = NSSavePanel()
        switch format {
        case "markdown":
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
            panel.nameFieldStringValue = "premise-\(record.seed).md"
        case "json":
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "premise-\(record.seed).json"
        default:
            panel.allowedContentTypes = [.plainText]
            panel.nameFieldStringValue = "premise-\(record.seed).txt"
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if format == "json" {
                let enc = JSONEncoder()
                enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                let data = try enc.encode(record)
                try data.write(to: url, options: .atomic)
            } else if format == "markdown" {
                try SLPremiseRouletteEngine.renderPremiseMarkdown(record).write(to: url, atomically: true, encoding: .utf8)
            } else {
                try SLPremiseRouletteEngine.renderPremisePlainText(record).write(to: url, atomically: true, encoding: .utf8)
            }
            vaultStore.showToast("Exported premise '\(url.lastPathComponent)'.")
        } catch {
            vaultStore.showToast("Premise export error: \(error.localizedDescription)")
        }
    }

    public func createProjectFromPremise(_ record: SLPremiseRecord) {
        let cleanTitle = record.genreSlot.isEmpty ? "Premise Story" : "\(record.genreSlot) Premise"
        let created = createProject(
            title: cleanTitle,
            description: "Generated via Premise Roulette (Seed #\(record.seed))",
            genre: record.genreSlot,
            initialIdeas: record.premiseText,
            projectRules: "",
            autoAnalyze: false
        )
        guard let project = created else { return }
        injectPremiseComponents(record, into: project)
        vaultStore.showToast("Created '\(project.title)' from premise.")
    }

    public func sendPremiseToActiveProject(_ record: SLPremiseRecord) {
        guard var project = selectedProject else {
            createProjectFromPremise(record)
            return
        }
        if project.initialIdeas.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            project.initialIdeas = record.premiseText
        } else {
            project.initialIdeas += "\n\n" + record.premiseText
        }
        updateProject(project, silent: true)
        injectPremiseComponents(record, into: project)
        vaultStore.showToast("Sent premise & components into '\(project.title)'.")
    }

    private func injectPremiseComponents(_ record: SLPremiseRecord, into project: SLProject) {
        let pairs: [(String, SLElementType)] = [
            (record.characterSlot, .character),
            (record.locationSlot, .location),
            (record.goalSlot, .goal),
            (record.conflictSlot, .conflict),
            (record.mechanismSlot, .mechanism),
            (record.twistSlot, .concept)
        ]
        var createdIds: [SLStoryElement] = []
        for (name, type) in pairs {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if elements.contains(where: { SLTextSimilarity.normalize($0.name) == SLTextSimilarity.normalize(trimmed) }) {
                continue
            }
            let el = SLStoryElement(
                projectId: project.id,
                name: trimmed,
                type: type,
                description: "Seeded from Premise Roulette (#\(record.seed))",
                source: .generated,
                status: .accepted
            )
            try? repository.createSceneLabElement(el)
            createdIds.append(el)
        }
        if let loc = createdIds.first(where: { $0.type == .location }),
           let ch = createdIds.first(where: { $0.type == .character }) {
            let rel = SLRelationship(projectId: project.id, sourceElementId: ch.id, targetElementId: loc.id, type: .locatedIn)
            try? repository.createSceneLabRelationship(rel)
        }
        reloadProjectContents()
        selectedElementId = createdIds.first?.id ?? selectedElementId
    }

    private func replacePremiseInMemoryAndDB(_ updated: SLPremiseRecord) {
        if let idx = activePremises.firstIndex(where: { $0.id == updated.id }) {
            activePremises[idx] = updated
        } else {
            activePremises.insert(updated, at: 0)
        }
        try? repository.upsertSceneLabPremiseRecord(updated)
        savedPremises = (try? repository.fetchSceneLabPremiseRecords(limit: 200)) ?? savedPremises
    }

    // MARK: - Element Pools CRUD & Import/Export

    public func addCustomPoolItem(category: SLPoolCategory, text: String, tags: [String] = [], weight: Double = 1.0, isAdultThemed: Bool = false) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let item = SLPoolItem(
            id: "custom::\(UUID().uuidString)",
            category: category,
            text: trimmed,
            tags: tags,
            weight: max(0.1, weight),
            isBuiltIn: false,
            isExcluded: false,
            isFavorite: false,
            isAdultThemed: isAdultThemed,
            createdAt: Date().timeIntervalSince1970
        )
        do {
            try repository.upsertSceneLabPoolItem(item)
            poolOverrides = try repository.fetchSceneLabPoolOverrides()
            vaultStore.showToast("Added '\(trimmed)' to \(category.displayName).")
        } catch {
            vaultStore.showToast("Pool add error: \(error.localizedDescription)")
        }
    }

    public func togglePoolItemExcluded(_ item: SLPoolItem) {
        var updated = item
        updated.isExcluded.toggle()
        try? repository.upsertSceneLabPoolItem(updated)
        poolOverrides = (try? repository.fetchSceneLabPoolOverrides()) ?? poolOverrides
    }

    public func togglePoolItemFavorite(_ item: SLPoolItem) {
        var updated = item
        updated.isFavorite.toggle()
        try? repository.upsertSceneLabPoolItem(updated)
        poolOverrides = (try? repository.fetchSceneLabPoolOverrides()) ?? poolOverrides
    }

    public func updatePoolItemWeight(_ item: SLPoolItem, weight: Double) {
        var updated = item
        updated.weight = max(0.1, min(5.0, weight))
        try? repository.upsertSceneLabPoolItem(updated)
        poolOverrides = (try? repository.fetchSceneLabPoolOverrides()) ?? poolOverrides
    }

    public func deleteCustomPoolItem(_ item: SLPoolItem) {
        guard !item.isBuiltIn else { return }
        try? repository.deleteSceneLabPoolItem(id: item.id)
        poolOverrides = (try? repository.fetchSceneLabPoolOverrides()) ?? poolOverrides
    }

    public func exportPoolsJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "scenelab-pools.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bundle = SLPoolExportBundle(items: allPoolItems)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try enc.encode(bundle)
            try data.write(to: url, options: .atomic)
            vaultStore.showToast("Exported \(bundle.items.count) pool items.")
        } catch {
            vaultStore.showToast("Pool export error: \(error.localizedDescription)")
        }
    }

    public func importPoolsJSON() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let bundle = try JSONDecoder().decode(SLPoolExportBundle.self, from: data)
            for item in bundle.items {
                try repository.upsertSceneLabPoolItem(item)
            }
            poolOverrides = try repository.fetchSceneLabPoolOverrides()
            vaultStore.showToast("Imported \(bundle.items.count) pool item(s).")
        } catch {
            vaultStore.showToast("Pool import error: \(error.localizedDescription)")
        }
    }

    // MARK: - Engine 02 Advanced Actions (Refiner, Scene Skeleton, Sequence Chain, History)

    public func refineSuggestionCandidate(_ candidate: SLSuggestionCandidate, action: SLCardRefinementAction) {
        let refined = SLCardRefiner.refine(candidate: candidate, action: action, elements: elements, pools: allPoolItems)
        if let idx = suggestions.firstIndex(where: { $0.id == candidate.id }) {
            suggestions[idx] = refined
        }
    }

    public func copySuggestionToClipboard(_ candidate: SLSuggestionCandidate) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("\(candidate.title)\n\(candidate.detail)", forType: .string)
        vaultStore.showToast("Copied suggestion to clipboard.")
    }

    public func generateSceneSkeleton(customInput: String = "") {
        guard let project = selectedProject else { return }
        sceneSkeletonBeats = SLSceneSkeletonEngine.expand(
            anchor: selectedElement,
            customInput: customInput,
            preset: sceneSkeletonPreset,
            project: project,
            elements: elements,
            pools: allPoolItems
        )
    }

    public func commitSceneSkeletonToOutline() {
        guard let project = selectedProject, !sceneSkeletonBeats.isEmpty else { return }
        let sectionName = selectedElement?.name ?? "Scene Skeleton"
        var nextOrder = (outlineElements.map(\.outlineOrder).max() ?? -1) + 1
        for beat in sceneSkeletonBeats {
            let el = SLStoryElement(
                projectId: project.id,
                name: "[\(beat.roleLabel)] \(beat.title)",
                type: .scene,
                description: beat.summary,
                parentId: selectedElementId,
                source: .generated,
                status: .accepted,
                generationMode: SLGenerationMode.sceneExpansion.rawValue,
                isInOutline: true,
                outlineOrder: nextOrder,
                outlineSection: sectionName
            )
            try? repository.createSceneLabElement(el)
            nextOrder += 1
        }
        reloadProjectContents()
        vaultStore.showToast("Added \(sceneSkeletonBeats.count) skeleton beat(s) to Outline.")
    }

    public func generateSequenceChain(customInput: String = "") {
        guard let project = selectedProject else { return }
        sequenceChainSteps = SLSequenceChainEngine.buildChain(
            anchor: selectedElement,
            customInput: customInput,
            project: project,
            elements: elements,
            pools: allPoolItems
        )
    }

    public func appendTransitionToSequence() {
        guard sequenceChainSteps.count >= 2 else { return }
        let last = sequenceChainSteps[sequenceChainSteps.count - 1]
        let prev = sequenceChainSteps[sequenceChainSteps.count - 2]
        var bridge = SLSequenceChainEngine.generateTransition(between: prev.title, and: last.title, pools: allPoolItems)
        bridge.stepOrder = sequenceChainSteps.count
        sequenceChainSteps.insert(bridge, at: sequenceChainSteps.count - 1)
        for i in sequenceChainSteps.indices { sequenceChainSteps[i].stepOrder = i + 1 }
    }

    public func appendEndingToSequence() {
        let subject = selectedElement?.name ?? (selectedProject?.title ?? "Sequence")
        var ending = SLSequenceChainEngine.generateEnding(for: subject, elements: elements, pools: allPoolItems)
        ending.stepOrder = sequenceChainSteps.count + 1
        sequenceChainSteps.append(ending)
    }

    public func commitSequenceChainToOutline() {
        guard let project = selectedProject, !sequenceChainSteps.isEmpty else { return }
        var nextOrder = (outlineElements.map(\.outlineOrder).max() ?? -1) + 1
        for step in sequenceChainSteps {
            let el = SLStoryElement(
                projectId: project.id,
                name: step.title,
                type: step.suggestedType,
                description: step.detail,
                parentId: selectedElementId,
                source: .generated,
                status: .accepted,
                generationMode: "sequenceChain",
                isInOutline: true,
                outlineOrder: nextOrder,
                outlineSection: step.stageLabel
            )
            try? repository.createSceneLabElement(el)
            nextOrder += 1
        }
        reloadProjectContents()
        vaultStore.showToast("Added \(sequenceChainSteps.count) sequence step(s) to Outline.")
    }

    public func toggleHistoryFavorite(_ record: SLGenerationRecord) {
        var updated = record
        updated.isFavorite.toggle()
        try? repository.upsertSceneLabGenerationRecord(updated)
        if let pid = selectedProject?.id {
            generationHistory = (try? repository.fetchSceneLabGenerationRecords(projectId: pid, limit: 200)) ?? generationHistory
        }
    }

    public func clearGenerationHistory(keepFavorites: Bool = true) {
        try? repository.clearSceneLabGenerationHistory(projectId: selectedProject?.id, keepFavorites: keepFavorites)
        recentPoolIdsUsed.removeAll()
        recentTemplateIdsUsed.removeAll()
        if let pid = selectedProject?.id {
            generationHistory = (try? repository.fetchSceneLabGenerationRecords(projectId: pid, limit: 200)) ?? []
        }
        vaultStore.showToast("Cleared generation history.")
    }
}
