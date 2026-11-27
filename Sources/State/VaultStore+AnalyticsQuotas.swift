import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension VaultStore {

    public var storyOverviewReport: StoryOverviewReport {
        StoryOverviewEngine.buildReport(
            chapters: storyChapters,
            characters: characters,
            orderedPages: orderedStoryPages
        )
    }

    public var storyOpenGapsReport: StoryOpenGapsReport {
        StoryOverviewEngine.buildOpenGapsReport(
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements
        )
    }

    public func copyOpenGapsShotList() {
        let report = storyOpenGapsReport
        let text = report.renderShotListText(
            projectName: selectedProject?.name ?? "Story",
            filter: storyGapFilterMode
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("Copied Open Gaps shot list to clipboard.")
    }

    // MARK: - Story Overview Deep Analytics, Story Doctor & Motifs

    public var storyComprehensiveAnalytics: StoryComprehensiveAnalytics {
        StoryAnalyticsEngine.buildAnalytics(
            projectName: selectedProject?.name ?? "Story",
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements,
            characters: characters,
            orderedPages: orderedStoryPages,
            preFlightReport: preFlightReport,
            motifs: storyMotifs,
            dismissedFindingKeys: dismissedAuditKeys,
            thresholds: storyAuditThresholds
        )
    }

    public var storyTagMixForSelectedCategory: [StoryCategoryChapterMix] {
        StoryAnalyticsEngine.buildTagMix(
            categoryId: storyPacingTagCategoryId,
            chapters: storyChapters,
            orderedPages: orderedStoryPages
        )
    }

    public func createStoryMotif(
        label: String,
        matchTags: [String],
        matchInNotesAndPrompts: Bool = true,
        minPerChapter: Int? = nil,
        maxPerChapter: Int? = nil,
        maxGapChapters: Int? = 3
    ) {
        guard let project = selectedProject else { return }
        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTags = matchTags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let finalLabel = cleanLabel.isEmpty ? (cleanTags.first ?? "") : cleanLabel
        guard !finalLabel.isEmpty else {
            showToast("Enter a motif name or at least one tag.")
            return
        }
        let finalTags = cleanTags.isEmpty ? [finalLabel] : cleanTags
        let rule = StoryMotifRule(
            projectId: project.id,
            label: finalLabel,
            matchTags: finalTags,
            matchInNotesAndPrompts: matchInNotesAndPrompts,
            minPerChapter: minPerChapter,
            maxPerChapter: maxPerChapter,
            maxGapChapters: maxGapChapters
        )
        do {
            try repository.upsertStoryMotif(rule)
            reloadStory()
            showToast("Added motif '\(rule.label)'.")
        } catch {
            showToast("Motif save error: \(error.localizedDescription)")
        }
    }

    public func deleteStoryMotif(_ motif: StoryMotifRule) {
        do {
            try repository.deleteStoryMotif(id: motif.id)
            if case .motif(let mid, _) = storyOverviewSelection, mid == motif.id {
                storyOverviewSelection = nil
            }
            reloadStory()
            showToast("Removed motif '\(motif.label)'.")
        } catch {
            showToast("Motif delete error: \(error.localizedDescription)")
        }
    }

    public func setAuditFindingDismissed(_ findingKey: String, dismissed: Bool) {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.setAuditFindingDismissed(projectId: projectId, findingKey: findingKey, dismissed: dismissed)
            if dismissed {
                dismissedAuditKeys.insert(findingKey)
                showToast("Marked intentional / ignored.")
            } else {
                dismissedAuditKeys.remove(findingKey)
                showToast("Restored Story Doctor finding.")
            }
        } catch {
            showToast("Dismiss error: \(error.localizedDescription)")
        }
    }

    public func restoreAllDismissedAuditFindings() {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.clearDismissedAuditKeys(projectId: projectId)
            dismissedAuditKeys.removeAll()
            storyDoctorShowDismissed = false
            showToast("Restored all dismissed Story Doctor findings.")
        } catch {
            showToast("Restore findings error: \(error.localizedDescription)")
        }
    }

    public func resetStoryAuditThresholds() {
        storyAuditThresholds = .default
        showToast("Reset Story Doctor thresholds to defaults.")
    }

    public func renderedFullStoryAuditReport() -> String {
        let overview = storyOverviewReport
        let gaps = storyOpenGapsReport
        let analytics = storyComprehensiveAnalytics
        return StoryAnalyticsEngine.renderFullAuditMarkdownReport(
            projectName: selectedProject?.name ?? "Story",
            analytics: analytics,
            overviewReport: overview,
            openGapsReport: gaps
        )
    }

    public func copyFullStoryAuditReport() {
        let md = renderedFullStoryAuditReport()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        showToast("Copied full Story Audit report (Markdown).")
    }

    public func exportFullStoryAuditReportMarkdown() {
        let nameSlug = ImageIntegrityEngine.slugify(selectedProject?.name ?? "story")
        let defaultName = (nameSlug.isEmpty ? "story" : nameSlug) + "_audit_report.md"
        saveMarkdownReport(
            defaultFilename: defaultName,
            title: "Export Full Story Audit Report (.md)",
            markdown: renderedFullStoryAuditReport()
        )
    }

    // MARK: - Story Quotas Report & CRUD

    public var storyQuotaReport: StoryQuotaReport {
        StoryQuotaEngine.buildReport(
            chapters: storyChapters,
            beats: storyBeats,
            placements: storyPlacements,
            assets: assets,
            characters: characters,
            quotas: storyQuotas,
            tagCategoryMap: tagCategoryMap
        )
    }

    public func upsertStoryQuota(
        chapterId: String?,
        characterId: String?,
        tagName: String?,
        requiredCount: Int,
        leadOnly: Bool = false,
        note: String = "",
        addToExisting: Bool = false
    ) {
        guard let projectId = selectedProject?.id else { return }
        do {
            let saved = try repository.upsertStoryQuota(
                projectId: projectId,
                chapterId: chapterId,
                characterId: characterId,
                tagName: tagName,
                requiredCount: requiredCount,
                leadOnly: leadOnly,
                note: note,
                addToExisting: addToExisting
            )
            storyQuotas = try repository.fetchStoryQuotas(projectId: projectId)
            if let saved {
                selectedStoryQuotaId = saved.id
            } else if let qid = selectedStoryQuotaId, !storyQuotas.contains(where: { $0.id == qid }) {
                selectedStoryQuotaId = nil
            }
            showToast(saved == nil ? "Removed Story quota." : "Saved Story quota rule.")
        } catch {
            showToast("Story quota save error: \(error.localizedDescription)")
        }
    }

    public func updateStoryQuota(
        id: String,
        requiredCount: Int,
        leadOnly: Bool? = nil,
        note: String? = nil
    ) {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.updateStoryQuota(
                id: id,
                requiredCount: requiredCount,
                leadOnly: leadOnly,
                note: note
            )
            storyQuotas = try repository.fetchStoryQuotas(projectId: projectId)
            if let qid = selectedStoryQuotaId, !storyQuotas.contains(where: { $0.id == qid }) {
                selectedStoryQuotaId = nil
            }
            showToast(requiredCount <= 0 ? "Removed Story quota." : "Updated Story quota.")
        } catch {
            showToast("Story quota update error: \(error.localizedDescription)")
        }
    }

    public func deleteStoryQuota(id: String) {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.deleteStoryQuota(id: id)
            storyQuotas = try repository.fetchStoryQuotas(projectId: projectId)
            if selectedStoryQuotaId == id {
                selectedStoryQuotaId = nil
            }
            showToast("Deleted Story quota.")
        } catch {
            showToast("Story quota delete error: \(error.localizedDescription)")
        }
    }

    public func clearStoryQuotas() {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.clearStoryQuotas(projectId: projectId)
            storyQuotas = []
            selectedStoryQuotaId = nil
            showToast("Cleared all Story quotas for this project.")
        } catch {
            showToast("Clear quotas error: \(error.localizedDescription)")
        }
    }

    public func copyStoryQuotasReport() {
        let md = StoryQuotaEngine.renderMarkdownReport(
            projectName: selectedProject?.name ?? "Story",
            report: storyQuotaReport
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        showToast("Copied Story Quotas report (Markdown).")
    }

    public func exportStoryQuotasReportMarkdown() {
        let nameSlug = ImageIntegrityEngine.slugify(selectedProject?.name ?? "story")
        let defaultName = (nameSlug.isEmpty ? "story" : nameSlug) + "_quotas_report.md"
        let md = StoryQuotaEngine.renderMarkdownReport(
            projectName: selectedProject?.name ?? "Story",
            report: storyQuotaReport
        )
        saveMarkdownReport(
            defaultFilename: defaultName,
            title: "Export Story Quotas Report (.md)",
            markdown: md
        )
    }

    public func openVaultForStoryQuota(_ item: StoryQuotaProgressItem, navState: NavigationState) {
        openVaultAssetsFiltered(
            navState: navState,
            characterId: item.quota.characterId,
            tagName: item.quota.tagName,
            storyUsage: .unassigned,
            assetIds: item.quota.leadOnly ? Set(item.unusedVaultCandidateIds) : nil
        )
    }

    // MARK: - Vault Overview Analytics, Duplicates & Tag Hygiene

    public var vaultComprehensiveAnalytics: VaultComprehensiveAnalytics {
        VaultOverviewEngine.buildAnalytics(
            assets: assets,
            characters: characters,
            tags: tags,
            healthReport: vaultHealthReport,
            dismissedDuplicateKeys: dismissedDuplicateClusterKeys,
            duplicateSensitivity: vaultDuplicateSensitivity,
            thresholds: vaultAuditThresholds
        )
    }

    public func ensureInitialVaultHealthScanIfNeeded() {
        guard !hasAutoScannedVaultHealthForCurrentProject,
              vaultHealthReport == nil,
              !isScanningVaultHealth,
              !assets.isEmpty else { return }
        hasAutoScannedVaultHealthForCurrentProject = true
        runVaultHealthScan()
    }

    public func resetVaultAuditThresholds() {
        vaultAuditThresholds = .default
        showToast("Reset Vault Overview thresholds to defaults.")
    }

    public func setDuplicateClusterDismissed(clusterKey: String, dismissed: Bool) {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.setDuplicateClusterDismissed(projectId: projectId, clusterKey: clusterKey, dismissed: dismissed)
            dismissedDuplicateClusterKeys = try repository.fetchDismissedDuplicateClusterKeys(projectId: projectId)
            if dismissed && !vaultDuplicatesShowDismissed,
               case .duplicateCluster(let selectedKey) = vaultOverviewSelection,
               selectedKey == clusterKey {
                vaultOverviewSelection = nil
            }
            showToast(dismissed ? "Marked cluster as 'Not a Duplicate'." : "Restored duplicate cluster.")
        } catch {
            showToast("Cluster update error: \(error.localizedDescription)")
        }
    }

    public func clearDismissedDuplicateClusters() {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.clearDismissedDuplicateClusterKeys(projectId: projectId)
            dismissedDuplicateClusterKeys.removeAll()
            vaultDuplicatesShowDismissed = false
            showToast("Restored all dismissed duplicate clusters.")
        } catch {
            showToast("Restore clusters error: \(error.localizedDescription)")
        }
    }

    public func mergeTag(source: String, into target: String) {
        do {
            let outcome = try repository.mergeTag(sourceName: source, targetName: target)
            if filterTags.contains(where: { $0.caseInsensitiveCompare(source) == .orderedSame }) {
                filterTags = Set(filterTags.filter { $0.caseInsensitiveCompare(source) != .orderedSame })
                filterTags.insert(target)
            }
            if triagePresetTags.contains(where: { $0.caseInsensitiveCompare(source) == .orderedSame }) {
                triagePresetTags = Set(triagePresetTags.filter { $0.caseInsensitiveCompare(source) != .orderedSame })
                triagePresetTags.insert(target)
            }
            if case .tagMergeCandidate(let src, _) = vaultOverviewSelection,
               src.caseInsensitiveCompare(source) == .orderedSame {
                vaultOverviewSelection = nil
            } else if case .tagDetail(let detailTag) = vaultOverviewSelection,
                      detailTag.caseInsensitiveCompare(source) == .orderedSame {
                vaultOverviewSelection = .tagDetail(tagName: target)
            }

            reloadAll()
            let affectedSet = Set(outcome.affectedAssetIds)
            if !affectedSet.isEmpty {
                reembedMetadataForAssets(ids: affectedSet)
            }
            showToast("Merged '#\(source)' → '#\(target)' across \(outcome.affectedAssetIds.count) image(s).")
        } catch {
            showToast("Tag merge error: \(error.localizedDescription)")
        }
    }

    public func deleteAllUnusedCustomTags() {
        do {
            let deletedCount = try repository.deleteUnusedCustomTags()
            reloadAll()
            if deletedCount > 0 {
                showToast("Deleted \(deletedCount) unused custom tag(s).")
            } else {
                showToast("No unused custom tags found.")
            }
        } catch {
            showToast("Tag cleanup error: \(error.localizedDescription)")
        }
    }

    public func renderedVaultAuditReport() -> String {
        VaultOverviewEngine.renderVaultAuditMarkdownReport(
            projectName: selectedProject?.name ?? "Vault",
            analytics: vaultComprehensiveAnalytics
        )
    }

    public func copyVaultAuditReport() {
        let md = renderedVaultAuditReport()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        showToast("Copied Vault Overview report (Markdown).")
    }

    public func exportVaultAuditReportMarkdown() {
        let nameSlug = ImageIntegrityEngine.slugify(selectedProject?.name ?? "vault")
        let defaultName = (nameSlug.isEmpty ? "vault" : nameSlug) + "_overview_report.md"
        saveMarkdownReport(
            defaultFilename: defaultName,
            title: "Export Vault Overview Report (.md)",
            markdown: renderedVaultAuditReport()
        )
    }

    // MARK: - Characters Overview & Tag Quotas

    public var characterQuotaOverviewReport: CharacterQuotaOverviewReport {
        CharacterQuotaEngine.buildReport(
            characters: characters,
            assets: assets,
            quotas: characterTagQuotas,
            tagCategoryMap: tagCategoryMap,
            scope: characterQuotaCountScope,
            leadOnly: characterQuotaLeadOnly
        )
    }

    func sanitizeCharacterOverviewSelection() {
        let report = characterQuotaOverviewReport
        if case .category(let catId) = characterOverviewActiveTab,
           report.categorySummary(categoryId: catId) == nil {
            characterOverviewActiveTab = .allQuotas
        }
        guard let sel = characterOverviewSelection else { return }
        switch sel {
        case .quotaCell(let cid, let tag):
            if report.status(characterId: cid, tagName: tag) == nil {
                characterOverviewSelection = nil
            }
        case .characterSummary(let cid):
            if !characters.contains(where: { $0.id == cid }) {
                characterOverviewSelection = nil
            }
        case .categorySummary(let catId):
            if report.categorySummary(categoryId: catId) == nil {
                characterOverviewSelection = nil
            }
        }
    }

    public func setCharacterTagQuota(characterId: String, tagName: String, requiredCount: Int) {
        guard let projectId = selectedProject?.id else { return }
        do {
            try repository.setCharacterTagQuota(
                projectId: projectId,
                characterId: characterId,
                tagName: tagName,
                requiredCount: requiredCount
            )
            characterTagQuotas = try repository.fetchCharacterTagQuotas(projectId: projectId)
            sanitizeCharacterOverviewSelection()
        } catch {
            showToast("Quota update error: \(error.localizedDescription)")
        }
    }

    public func batchSetCharacterTagQuotas(
        characterIds: [String],
        tagCounts: [(tagName: String, requiredCount: Int)]
    ) {
        guard let projectId = selectedProject?.id,
              !characterIds.isEmpty,
              !tagCounts.isEmpty else { return }
        do {
            try repository.batchSetCharacterTagQuotas(
                projectId: projectId,
                characterIds: characterIds,
                tagCounts: tagCounts
            )
            characterTagQuotas = try repository.fetchCharacterTagQuotas(projectId: projectId)
            sanitizeCharacterOverviewSelection()
            let setCount = tagCounts.filter { $0.requiredCount > 0 }.count
            let clearCount = tagCounts.filter { $0.requiredCount <= 0 }.count
            if setCount > 0 && clearCount > 0 {
                showToast("Saved \(setCount) quota(s) & removed \(clearCount) for \(characterIds.count) character(s).")
            } else if setCount > 0 {
                showToast("Saved \(setCount) tag quota(s) for \(characterIds.count) character(s).")
            } else {
                showToast("Cleared \(clearCount) quota(s) for \(characterIds.count) character(s).")
            }
        } catch {
            showToast("Quota save error: \(error.localizedDescription)")
        }
    }

    public func copyCharacterTagQuotas(
        from sourceCharacterId: String,
        to targetCharacterIds: [String],
        replaceExisting: Bool
    ) {
        guard let projectId = selectedProject?.id else { return }
        do {
            let copied = try repository.copyCharacterTagQuotas(
                projectId: projectId,
                fromCharacterId: sourceCharacterId,
                toCharacterIds: targetCharacterIds,
                replaceExisting: replaceExisting
            )
            characterTagQuotas = try repository.fetchCharacterTagQuotas(projectId: projectId)
            sanitizeCharacterOverviewSelection()
            showToast("Copied \(copied) tag quota rule(s).")
        } catch {
            showToast("Copy quota error: \(error.localizedDescription)")
        }
    }

    public func copyCharacterMissingQuotaShotList() {
        let list = CharacterQuotaEngine.renderMissingShotList(
            projectName: selectedProject?.name ?? "Characters",
            report: characterQuotaOverviewReport
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(list, forType: .string)
        showToast("Copied missing character render shot list.")
    }

    public func exportCharacterQuotaReportMarkdown() {
        let nameSlug = ImageIntegrityEngine.slugify(selectedProject?.name ?? "characters")
        let defaultName = (nameSlug.isEmpty ? "characters" : nameSlug) + "_quotas_report.md"
        let md = CharacterQuotaEngine.renderQuotaMarkdownReport(
            projectName: selectedProject?.name ?? "Characters",
            report: characterQuotaOverviewReport
        )
        saveMarkdownReport(
            defaultFilename: defaultName,
            title: "Export Character Quotas Report (.md)",
            markdown: md
        )
    }

    private func saveMarkdownReport(defaultFilename: String, title: String, markdown: String) {
        let panel = NSSavePanel()
        panel.title = title
        panel.nameFieldStringValue = defaultFilename
        if let mdType = UTType(filenameExtension: "md") {
            panel.allowedContentTypes = [mdType, .plainText]
        } else {
            panel.allowedContentTypes = [.plainText]
        }
        guard panel.runModal() == .OK, let destURL = panel.url else { return }

        do {
            try markdown.write(to: destURL, atomically: true, encoding: .utf8)
            showToast("Saved '\(destURL.lastPathComponent)'.")
        } catch {
            showToast("Report export error: \(error.localizedDescription)")
        }
    }
}
