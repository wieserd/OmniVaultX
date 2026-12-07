import Foundation

// MARK: - Workspace 2 Schema & Repository Extensions

extension VaultRepository {

    public func setupWorkspace2Schema() throws {
        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS w2_project_config (
                project_id TEXT PRIMARY KEY REFERENCES projects(id) ON DELETE CASCADE,
                publication_format TEXT NOT NULL DEFAULT 'Manga / Comic',
                trim_width_mm REAL NOT NULL DEFAULT 148,
                trim_height_mm REAL NOT NULL DEFAULT 210,
                bleed_mm REAL NOT NULL DEFAULT 3.0,
                dpi INTEGER NOT NULL DEFAULT 300,
                color_space TEXT NOT NULL DEFAULT 'Grayscale',
                reading_direction TEXT NOT NULL DEFAULT 'RTL',
                default_pages_per_chapter INTEGER NOT NULL DEFAULT 12,
                soft_warn_max_pages_per_chapter INTEGER NOT NULL DEFAULT 16,
                target_deadline TEXT,
                t_minus_14_date TEXT,
                deadline_history_json TEXT NOT NULL DEFAULT '[]',
                global_style_prompt TEXT NOT NULL DEFAULT '',
                global_constraints_prompt TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_character_profiles (
                character_id TEXT PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                visual_identity_summary TEXT NOT NULL DEFAULT '',
                prompt_baseline TEXT NOT NULL DEFAULT '',
                prompt_constraints TEXT NOT NULL DEFAULT '',
                approved_reference_asset_ids_json TEXT NOT NULL DEFAULT '[]',
                signature_props TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_sections (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                subtitle TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_chapters (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                section_id TEXT NOT NULL REFERENCES w2_sections(id) ON DELETE CASCADE,
                chapter_number INTEGER NOT NULL DEFAULT 1,
                title TEXT NOT NULL,
                target_page_count INTEGER NOT NULL DEFAULT 12,
                story_summary TEXT NOT NULL DEFAULT '',
                status TEXT NOT NULL DEFAULT 'planned',
                over_limit_justification TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_pages (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                chapter_id TEXT NOT NULL REFERENCES w2_chapters(id) ON DELETE CASCADE,
                page_number INTEGER NOT NULL,
                spread_number INTEGER NOT NULL DEFAULT 1,
                is_spread_splash INTEGER NOT NULL DEFAULT 0,
                scene_description TEXT NOT NULL DEFAULT '',
                pose_action TEXT NOT NULL DEFAULT '',
                expression TEXT NOT NULL DEFAULT '',
                camera_shot TEXT NOT NULL DEFAULT '',
                background_preference TEXT NOT NULL DEFAULT 'minimal',
                focus_note TEXT NOT NULL DEFAULT '',
                transition_cut TEXT NOT NULL DEFAULT 'unspecified',
                change_from_previous TEXT NOT NULL DEFAULT '',
                primary_character_id TEXT REFERENCES characters(id) ON DELETE SET NULL,
                secondary_character_ids_json TEXT NOT NULL DEFAULT '[]',
                has_multiple_characters_flag INTEGER NOT NULL DEFAULT 0,
                has_props_flag INTEGER NOT NULL DEFAULT 0,
                complex_background_flag INTEGER NOT NULL DEFAULT 0,
                prompt_override TEXT,
                special_instructions TEXT NOT NULL DEFAULT '',
                image_status TEXT NOT NULL DEFAULT 'no_candidates',
                selected_candidate_id TEXT,
                qc_status TEXT NOT NULL DEFAULT 'pending',
                qc_notes TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_page_candidates (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                page_id TEXT NOT NULL REFERENCES w2_pages(id) ON DELETE CASCADE,
                asset_id TEXT REFERENCES assets(id) ON DELETE SET NULL,
                version_number INTEGER NOT NULL DEFAULT 1,
                file_path TEXT NOT NULL,
                original_filename TEXT NOT NULL,
                sha256 TEXT NOT NULL DEFAULT '',
                dhash INTEGER NOT NULL DEFAULT 0,
                width INTEGER NOT NULL DEFAULT 0,
                height INTEGER NOT NULL DEFAULT 0,
                file_size INTEGER NOT NULL DEFAULT 0,
                prompt_used TEXT NOT NULL DEFAULT '',
                model_name TEXT,
                seed TEXT,
                is_selected INTEGER NOT NULL DEFAULT 0,
                is_rejected INTEGER NOT NULL DEFAULT 0,
                rejection_note TEXT NOT NULL DEFAULT '',
                notes TEXT NOT NULL DEFAULT '',
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_qc_issues (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                chapter_id TEXT REFERENCES w2_chapters(id) ON DELETE CASCADE,
                page_id TEXT REFERENCES w2_pages(id) ON DELETE CASCADE,
                priority TEXT NOT NULL DEFAULT 'p2',
                title TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                status TEXT NOT NULL DEFAULT 'open',
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w2_checklists (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                category TEXT NOT NULL,
                item_key TEXT NOT NULL,
                label TEXT NOT NULL,
                is_checked INTEGER NOT NULL DEFAULT 0,
                notes TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL,
                UNIQUE(project_id, category, item_key)
            );

            CREATE TABLE IF NOT EXISTS w2_exports (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                export_type TEXT NOT NULL DEFAULT 'test_pdf',
                output_path TEXT NOT NULL,
                chapter_ids_json TEXT NOT NULL DEFAULT '[]',
                page_count INTEGER NOT NULL DEFAULT 0,
                notes TEXT NOT NULL DEFAULT '',
                created_at REAL NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_w2_char_profiles_project ON w2_character_profiles(project_id);
            CREATE INDEX IF NOT EXISTS idx_w2_sections_project ON w2_sections(project_id, sort_order);
            CREATE INDEX IF NOT EXISTS idx_w2_chapters_section ON w2_chapters(section_id, sort_order);
            CREATE INDEX IF NOT EXISTS idx_w2_chapters_project ON w2_chapters(project_id, chapter_number);
            CREATE INDEX IF NOT EXISTS idx_w2_pages_chapter ON w2_pages(chapter_id, sort_order, page_number);
            CREATE INDEX IF NOT EXISTS idx_w2_pages_project ON w2_pages(project_id);
            CREATE INDEX IF NOT EXISTS idx_w2_candidates_page ON w2_page_candidates(page_id, version_number);
            CREATE INDEX IF NOT EXISTS idx_w2_candidates_project ON w2_page_candidates(project_id);
            CREATE INDEX IF NOT EXISTS idx_w2_qc_issues_project ON w2_qc_issues(project_id, status, priority);
            CREATE INDEX IF NOT EXISTS idx_w2_checklists_project ON w2_checklists(project_id, category);
            CREATE INDEX IF NOT EXISTS idx_w2_exports_project ON w2_exports(project_id, created_at);
        """)
    }

    // MARK: - JSON Serialization Helpers

    private func encodeJSON<T: Encodable>(_ value: T, fallback: String) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let string = String(data: data, encoding: .utf8) else {
            return fallback
        }
        return string
    }

    private func decodeJSON<T: Decodable>(_ raw: String, as type: T.Type, fallback: T) -> T {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(T.self, from: data) else {
            return fallback
        }
        return decoded
    }

    // MARK: - Project Config

    public func fetchW2ProjectConfig(projectId: String) throws -> W2ProjectConfig {
        let rows = try db.query(
            sql: """
            SELECT project_id, publication_format, trim_width_mm, trim_height_mm, bleed_mm,
                   dpi, color_space, reading_direction, default_pages_per_chapter,
                   soft_warn_max_pages_per_chapter, target_deadline, t_minus_14_date,
                   deadline_history_json, global_style_prompt, global_constraints_prompt, updated_at
            FROM w2_project_config
            WHERE project_id = ?
            LIMIT 1;
            """,
            bindings: [projectId]
        ) { stmt in
            let deadline = SQLiteDatabase.columnOptionalString(stmt, index: 10)
            let savedTMinus14 = SQLiteDatabase.columnOptionalString(stmt, index: 11)
            let historyRaw = SQLiteDatabase.columnString(stmt, index: 12)
            let styleRaw = SQLiteDatabase.columnString(stmt, index: 13)
            let constraintsRaw = SQLiteDatabase.columnString(stmt, index: 14)

            return W2ProjectConfig(
                projectId: SQLiteDatabase.columnString(stmt, index: 0),
                publicationFormat: SQLiteDatabase.columnString(stmt, index: 1),
                trimWidthMm: SQLiteDatabase.columnDouble(stmt, index: 2),
                trimHeightMm: SQLiteDatabase.columnDouble(stmt, index: 3),
                bleedMm: SQLiteDatabase.columnDouble(stmt, index: 4),
                dpi: SQLiteDatabase.columnInt(stmt, index: 5),
                colorSpace: SQLiteDatabase.columnString(stmt, index: 6),
                readingDirection: SQLiteDatabase.columnString(stmt, index: 7),
                defaultPagesPerChapter: SQLiteDatabase.columnInt(stmt, index: 8),
                softWarnMaxPagesPerChapter: SQLiteDatabase.columnInt(stmt, index: 9),
                targetDeadline: deadline,
                tMinus14Date: savedTMinus14 ?? W2ProjectConfig.computeTMinus14Date(from: deadline),
                deadlineHistory: self.decodeJSON(historyRaw, as: [W2DeadlineHistoryEntry].self, fallback: []),
                globalStylePrompt: styleRaw.isEmpty ? W2ProjectConfig.defaultStylePrompt : styleRaw,
                globalConstraintsPrompt: constraintsRaw.isEmpty ? W2ProjectConfig.defaultConstraintsPrompt : constraintsRaw,
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 15)
            )
        }

        if let existing = rows.first {
            return existing
        }
        return W2ProjectConfig(projectId: projectId)
    }

    public func upsertW2ProjectConfig(_ config: W2ProjectConfig) throws {
        var normalized = config
        normalized.tMinus14Date = W2ProjectConfig.computeTMinus14Date(from: config.targetDeadline)
        normalized.updatedAt = Date().timeIntervalSince1970
        let historyJSON = encodeJSON(normalized.deadlineHistory, fallback: "[]")

        try db.executeUpdate(
            sql: """
            INSERT INTO w2_project_config (
                project_id, publication_format, trim_width_mm, trim_height_mm, bleed_mm,
                dpi, color_space, reading_direction, default_pages_per_chapter,
                soft_warn_max_pages_per_chapter, target_deadline, t_minus_14_date,
                deadline_history_json, global_style_prompt, global_constraints_prompt, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(project_id) DO UPDATE SET
                publication_format = excluded.publication_format,
                trim_width_mm = excluded.trim_width_mm,
                trim_height_mm = excluded.trim_height_mm,
                bleed_mm = excluded.bleed_mm,
                dpi = excluded.dpi,
                color_space = excluded.color_space,
                reading_direction = excluded.reading_direction,
                default_pages_per_chapter = excluded.default_pages_per_chapter,
                soft_warn_max_pages_per_chapter = excluded.soft_warn_max_pages_per_chapter,
                target_deadline = excluded.target_deadline,
                t_minus_14_date = excluded.t_minus_14_date,
                deadline_history_json = excluded.deadline_history_json,
                global_style_prompt = excluded.global_style_prompt,
                global_constraints_prompt = excluded.global_constraints_prompt,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                normalized.projectId,
                normalized.publicationFormat,
                normalized.trimWidthMm,
                normalized.trimHeightMm,
                normalized.bleedMm,
                normalized.dpi,
                normalized.colorSpace,
                normalized.readingDirection,
                normalized.defaultPagesPerChapter,
                normalized.softWarnMaxPagesPerChapter,
                normalized.targetDeadline,
                normalized.tMinus14Date,
                historyJSON,
                normalized.globalStylePrompt,
                normalized.globalConstraintsPrompt,
                normalized.updatedAt
            ]
        )
    }

    // MARK: - Character Profiles

    public func fetchW2CharacterProfiles(projectId: String) throws -> [W2CharacterProfile] {
        try db.query(
            sql: """
            SELECT character_id, project_id, visual_identity_summary, prompt_baseline,
                   prompt_constraints, approved_reference_asset_ids_json, signature_props, updated_at
            FROM w2_character_profiles
            WHERE project_id = ?
            ORDER BY updated_at DESC;
            """,
            bindings: [projectId]
        ) { stmt in
            let refsRaw = SQLiteDatabase.columnString(stmt, index: 5)
            return W2CharacterProfile(
                characterId: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                visualIdentitySummary: SQLiteDatabase.columnString(stmt, index: 2),
                promptBaseline: SQLiteDatabase.columnString(stmt, index: 3),
                promptConstraints: SQLiteDatabase.columnString(stmt, index: 4),
                approvedReferenceAssetIds: self.decodeJSON(refsRaw, as: [String].self, fallback: []),
                signatureProps: SQLiteDatabase.columnString(stmt, index: 6),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    public func upsertW2CharacterProfile(_ profile: W2CharacterProfile) throws {
        let now = Date().timeIntervalSince1970
        let refsJSON = encodeJSON(profile.approvedReferenceAssetIds, fallback: "[]")

        try db.executeUpdate(
            sql: """
            INSERT INTO w2_character_profiles (
                character_id, project_id, visual_identity_summary, prompt_baseline,
                prompt_constraints, approved_reference_asset_ids_json, signature_props, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(character_id) DO UPDATE SET
                project_id = excluded.project_id,
                visual_identity_summary = excluded.visual_identity_summary,
                prompt_baseline = excluded.prompt_baseline,
                prompt_constraints = excluded.prompt_constraints,
                approved_reference_asset_ids_json = excluded.approved_reference_asset_ids_json,
                signature_props = excluded.signature_props,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                profile.characterId,
                profile.projectId,
                profile.visualIdentitySummary,
                profile.promptBaseline,
                profile.promptConstraints,
                refsJSON,
                profile.signatureProps,
                now
            ]
        )
    }

    // MARK: - Sections

    public func fetchW2Sections(projectId: String) throws -> [W2Section] {
        try db.query(
            sql: """
            SELECT id, project_id, title, subtitle, sort_order, created_at
            FROM w2_sections
            WHERE project_id = ?
            ORDER BY sort_order ASC, created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            W2Section(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                title: SQLiteDatabase.columnString(stmt, index: 2),
                subtitle: SQLiteDatabase.columnString(stmt, index: 3),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 4),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 5)
            )
        }
    }

    @discardableResult
    public func createW2Section(projectId: String, title: String, subtitle: String = "") throws -> W2Section {
        let maxSortRows = try db.query(
            sql: "SELECT COALESCE(MAX(sort_order), -1) FROM w2_sections WHERE project_id = ?;",
            bindings: [projectId]
        ) { stmt in
            SQLiteDatabase.columnInt(stmt, index: 0)
        }
        let nextSort = (maxSortRows.first ?? -1) + 1
        let section = W2Section(
            id: UUID().uuidString,
            projectId: projectId,
            title: title,
            subtitle: subtitle,
            sortOrder: nextSort
        )
        try db.executeUpdate(
            sql: """
            INSERT INTO w2_sections (id, project_id, title, subtitle, sort_order, created_at)
            VALUES (?, ?, ?, ?, ?, ?);
            """,
            bindings: [section.id, section.projectId, section.title, section.subtitle, section.sortOrder, section.createdAt]
        )
        return section
    }

    public func updateW2Section(_ section: W2Section) throws {
        try db.executeUpdate(
            sql: "UPDATE w2_sections SET title = ?, subtitle = ?, sort_order = ? WHERE id = ?;",
            bindings: [section.title, section.subtitle, section.sortOrder, section.id]
        )
    }

    public func deleteW2Section(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM w2_sections WHERE id = ?;", bindings: [id])
    }

    // MARK: - Chapters

    public func fetchW2Chapters(projectId: String) throws -> [W2Chapter] {
        try db.query(
            sql: """
            SELECT id, project_id, section_id, chapter_number, title, target_page_count,
                   story_summary, status, over_limit_justification, sort_order, created_at, updated_at
            FROM w2_chapters
            WHERE project_id = ?
            ORDER BY sort_order ASC, chapter_number ASC, created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            let statusRaw = SQLiteDatabase.columnString(stmt, index: 7)
            return W2Chapter(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                sectionId: SQLiteDatabase.columnString(stmt, index: 2),
                chapterNumber: SQLiteDatabase.columnInt(stmt, index: 3),
                title: SQLiteDatabase.columnString(stmt, index: 4),
                targetPageCount: SQLiteDatabase.columnInt(stmt, index: 5),
                storySummary: SQLiteDatabase.columnString(stmt, index: 6),
                status: W2ChapterStatus(rawValue: statusRaw) ?? .planned,
                overLimitJustification: SQLiteDatabase.columnString(stmt, index: 8),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 9),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 10),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 11)
            )
        }
    }

    @discardableResult
    public func createW2Chapter(
        projectId: String,
        sectionId: String,
        title: String,
        targetPageCount: Int = 12,
        storySummary: String = "",
        scaffold: W2SpreadScaffold.Preset = .empty
    ) throws -> (chapter: W2Chapter, pages: [W2Page]) {
        try db.transaction {
            let maxSortRows = try db.query(
                sql: "SELECT COALESCE(MAX(sort_order), -1), COALESCE(MAX(chapter_number), 0) FROM w2_chapters WHERE project_id = ?;",
                bindings: [projectId]
            ) { stmt in
                (SQLiteDatabase.columnInt(stmt, index: 0), SQLiteDatabase.columnInt(stmt, index: 1))
            }
            let nextSort = (maxSortRows.first?.0 ?? -1) + 1
            let nextNumber = (maxSortRows.first?.1 ?? 0) + 1
            let resolvedTarget = scaffold == .empty ? max(1, targetPageCount) : scaffold.targetPages

            let chapter = W2Chapter(
                id: UUID().uuidString,
                projectId: projectId,
                sectionId: sectionId,
                chapterNumber: nextNumber,
                title: title,
                targetPageCount: resolvedTarget,
                storySummary: storySummary,
                status: .planned,
                overLimitJustification: "",
                sortOrder: nextSort
            )

            try db.executeUpdate(
                sql: """
                INSERT INTO w2_chapters (
                    id, project_id, section_id, chapter_number, title, target_page_count,
                    story_summary, status, over_limit_justification, sort_order, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    chapter.id,
                    chapter.projectId,
                    chapter.sectionId,
                    chapter.chapterNumber,
                    chapter.title,
                    chapter.targetPageCount,
                    chapter.storySummary,
                    chapter.status.rawValue,
                    chapter.overLimitJustification,
                    chapter.sortOrder,
                    chapter.createdAt,
                    chapter.updatedAt
                ]
            )

            let generatedPages = W2SpreadScaffold.generatePages(
                projectId: projectId,
                chapterId: chapter.id,
                preset: scaffold
            )
            for page in generatedPages {
                try insertW2PageStatement(page)
            }
            return (chapter, generatedPages)
        }
    }

    public func updateW2Chapter(_ chapter: W2Chapter) throws {
        let now = Date().timeIntervalSince1970
        try db.executeUpdate(
            sql: """
            UPDATE w2_chapters SET
                section_id = ?, chapter_number = ?, title = ?, target_page_count = ?,
                story_summary = ?, status = ?, over_limit_justification = ?,
                sort_order = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                chapter.sectionId,
                chapter.chapterNumber,
                chapter.title,
                chapter.targetPageCount,
                chapter.storySummary,
                chapter.status.rawValue,
                chapter.overLimitJustification,
                chapter.sortOrder,
                now,
                chapter.id
            ]
        )
    }

    public func deleteW2Chapter(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM w2_chapters WHERE id = ?;", bindings: [id])
    }

    // MARK: - Pages

    public func fetchW2Pages(projectId: String) throws -> [W2Page] {
        try db.query(
            sql: """
            SELECT id, project_id, chapter_id, page_number, spread_number, is_spread_splash,
                   scene_description, pose_action, expression, camera_shot, background_preference,
                   focus_note, transition_cut, change_from_previous, primary_character_id,
                   secondary_character_ids_json, has_multiple_characters_flag, has_props_flag,
                   complex_background_flag, prompt_override, special_instructions,
                   image_status, selected_candidate_id, qc_status, qc_notes,
                   sort_order, created_at, updated_at
            FROM w2_pages
            WHERE project_id = ?
            ORDER BY chapter_id ASC, sort_order ASC, page_number ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            self.mapW2Page(stmt: stmt)
        }
    }

    private func mapW2Page(stmt: OpaquePointer) -> W2Page {
        let bgRaw = SQLiteDatabase.columnString(stmt, index: 10)
        let cutRaw = SQLiteDatabase.columnString(stmt, index: 12)
        let secRaw = SQLiteDatabase.columnString(stmt, index: 15)
        let imgStatusRaw = SQLiteDatabase.columnString(stmt, index: 21)
        let qcStatusRaw = SQLiteDatabase.columnString(stmt, index: 23)

        return W2Page(
            id: SQLiteDatabase.columnString(stmt, index: 0),
            projectId: SQLiteDatabase.columnString(stmt, index: 1),
            chapterId: SQLiteDatabase.columnString(stmt, index: 2),
            pageNumber: SQLiteDatabase.columnInt(stmt, index: 3),
            spreadNumber: SQLiteDatabase.columnInt(stmt, index: 4),
            isSpreadSplash: SQLiteDatabase.columnBool(stmt, index: 5),
            sceneDescription: SQLiteDatabase.columnString(stmt, index: 6),
            poseAction: SQLiteDatabase.columnString(stmt, index: 7),
            expression: SQLiteDatabase.columnString(stmt, index: 8),
            cameraShot: SQLiteDatabase.columnString(stmt, index: 9),
            backgroundPreference: W2BackgroundPreference(rawValue: bgRaw) ?? .minimal,
            focusNote: SQLiteDatabase.columnString(stmt, index: 11),
            transitionCut: W2SceneTransitionCut(rawValue: cutRaw) ?? .unspecified,
            changeFromPrevious: SQLiteDatabase.columnString(stmt, index: 13),
            primaryCharacterId: SQLiteDatabase.columnOptionalString(stmt, index: 14),
            secondaryCharacterIds: decodeJSON(secRaw, as: [String].self, fallback: []),
            hasMultipleCharactersFlag: SQLiteDatabase.columnBool(stmt, index: 16),
            hasPropsFlag: SQLiteDatabase.columnBool(stmt, index: 17),
            complexBackgroundFlag: SQLiteDatabase.columnBool(stmt, index: 18),
            promptOverride: SQLiteDatabase.columnOptionalString(stmt, index: 19),
            specialInstructions: SQLiteDatabase.columnString(stmt, index: 20),
            imageStatus: W2PageImageStatus(rawValue: imgStatusRaw) ?? .noCandidates,
            selectedCandidateId: SQLiteDatabase.columnOptionalString(stmt, index: 22),
            qcStatus: W2PageQCStatus(rawValue: qcStatusRaw) ?? .pending,
            qcNotes: SQLiteDatabase.columnString(stmt, index: 24),
            sortOrder: SQLiteDatabase.columnInt(stmt, index: 25),
            createdAt: SQLiteDatabase.columnDouble(stmt, index: 26),
            updatedAt: SQLiteDatabase.columnDouble(stmt, index: 27)
        )
    }

    private func insertW2PageStatement(_ page: W2Page) throws {
        let secJSON = encodeJSON(page.secondaryCharacterIds, fallback: "[]")
        try db.executeUpdate(
            sql: """
            INSERT INTO w2_pages (
                id, project_id, chapter_id, page_number, spread_number, is_spread_splash,
                scene_description, pose_action, expression, camera_shot, background_preference,
                focus_note, transition_cut, change_from_previous, primary_character_id,
                secondary_character_ids_json, has_multiple_characters_flag, has_props_flag,
                complex_background_flag, prompt_override, special_instructions,
                image_status, selected_candidate_id, qc_status, qc_notes,
                sort_order, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                page.id, page.projectId, page.chapterId, page.pageNumber, page.spreadNumber,
                page.isSpreadSplash ? 1 : 0, page.sceneDescription, page.poseAction, page.expression,
                page.cameraShot, page.backgroundPreference.rawValue, page.focusNote,
                page.transitionCut.rawValue, page.changeFromPrevious, page.primaryCharacterId,
                secJSON, page.hasMultipleCharactersFlag ? 1 : 0, page.hasPropsFlag ? 1 : 0,
                page.complexBackgroundFlag ? 1 : 0, page.promptOverride, page.specialInstructions,
                page.imageStatus.rawValue, page.selectedCandidateId, page.qcStatus.rawValue,
                page.qcNotes, page.sortOrder, page.createdAt, page.updatedAt
            ]
        )
    }

    @discardableResult
    public func createW2Page(projectId: String, chapterId: String) throws -> W2Page {
        try db.transaction {
            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(page_number), 0), COALESCE(MAX(sort_order), -1) FROM w2_pages WHERE chapter_id = ?;",
                bindings: [chapterId]
            ) { stmt in
                (SQLiteDatabase.columnInt(stmt, index: 0), SQLiteDatabase.columnInt(stmt, index: 1))
            }
            let nextNumber = (maxRows.first?.0 ?? 0) + 1
            let nextSort = (maxRows.first?.1 ?? -1) + 1
            let page = W2Page(
                projectId: projectId,
                chapterId: chapterId,
                pageNumber: nextNumber,
                spreadNumber: W2Page.computeSpreadNumber(forPageNumber: nextNumber),
                transitionCut: nextNumber == 1 ? .unspecified : .actionToAction,
                sortOrder: nextSort
            )
            try insertW2PageStatement(page)
            return page
        }
    }

    public func updateW2Page(_ page: W2Page) throws {
        let now = Date().timeIntervalSince1970
        let secJSON = encodeJSON(page.secondaryCharacterIds.filter { $0 != page.primaryCharacterId }, fallback: "[]")
        let spreadNum = W2Page.computeSpreadNumber(forPageNumber: page.pageNumber)

        try db.executeUpdate(
            sql: """
            UPDATE w2_pages SET
                page_number = ?, spread_number = ?, is_spread_splash = ?,
                scene_description = ?, pose_action = ?, expression = ?, camera_shot = ?,
                background_preference = ?, focus_note = ?, transition_cut = ?,
                change_from_previous = ?, primary_character_id = ?, secondary_character_ids_json = ?,
                has_multiple_characters_flag = ?, has_props_flag = ?, complex_background_flag = ?,
                prompt_override = ?, special_instructions = ?, image_status = ?,
                selected_candidate_id = ?, qc_status = ?, qc_notes = ?, sort_order = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                page.pageNumber, spreadNum, page.isSpreadSplash ? 1 : 0,
                page.sceneDescription, page.poseAction, page.expression, page.cameraShot,
                page.backgroundPreference.rawValue, page.focusNote, page.transitionCut.rawValue,
                page.changeFromPrevious, page.primaryCharacterId, secJSON,
                page.hasMultipleCharactersFlag ? 1 : 0, page.hasPropsFlag ? 1 : 0,
                page.complexBackgroundFlag ? 1 : 0, page.promptOverride, page.specialInstructions,
                page.imageStatus.rawValue, page.selectedCandidateId, page.qcStatus.rawValue,
                page.qcNotes, page.sortOrder, now, page.id
            ]
        )
    }

    public func reorderW2Pages(chapterId: String, orderedPageIds: [String]) throws {
        try db.transaction {
            let now = Date().timeIntervalSince1970
            for (index, pageId) in orderedPageIds.enumerated() {
                let pageNumber = index + 1
                let spreadNumber = W2Page.computeSpreadNumber(forPageNumber: pageNumber)
                try db.executeUpdate(
                    sql: """
                    UPDATE w2_pages
                    SET page_number = ?, spread_number = ?, sort_order = ?, updated_at = ?
                    WHERE id = ? AND chapter_id = ?;
                    """,
                    bindings: [pageNumber, spreadNumber, index, now, pageId, chapterId]
                )
            }
        }
    }

    public func deleteW2Page(id: String) throws {
        try db.transaction {
            let chapterRows = try db.query(
                sql: "SELECT chapter_id FROM w2_pages WHERE id = ? LIMIT 1;",
                bindings: [id]
            ) { stmt in
                SQLiteDatabase.columnString(stmt, index: 0)
            }
            try db.executeUpdate(sql: "DELETE FROM w2_pages WHERE id = ?;", bindings: [id])

            if let chapterId = chapterRows.first, !chapterId.isEmpty {
                let remainingIds = try db.query(
                    sql: "SELECT id FROM w2_pages WHERE chapter_id = ? ORDER BY sort_order ASC, page_number ASC;",
                    bindings: [chapterId]
                ) { stmt in
                    SQLiteDatabase.columnString(stmt, index: 0)
                }
                let now = Date().timeIntervalSince1970
                for (index, pid) in remainingIds.enumerated() {
                    let num = index + 1
                    try db.executeUpdate(
                        sql: "UPDATE w2_pages SET page_number = ?, spread_number = ?, sort_order = ?, updated_at = ? WHERE id = ?;",
                        bindings: [num, W2Page.computeSpreadNumber(forPageNumber: num), index, now, pid]
                    )
                }
            }
        }
    }

    // MARK: - Candidates (Non-Destructive Versioning)

    public func fetchW2Candidates(projectId: String) throws -> [W2PageCandidate] {
        try db.query(
            sql: """
            SELECT id, project_id, page_id, asset_id, version_number, file_path, original_filename,
                   sha256, dhash, width, height, file_size, prompt_used, model_name, seed,
                   is_selected, is_rejected, rejection_note, notes, created_at
            FROM w2_page_candidates
            WHERE project_id = ?
            ORDER BY page_id ASC, version_number DESC, created_at DESC;
            """,
            bindings: [projectId]
        ) { stmt in
            W2PageCandidate(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                pageId: SQLiteDatabase.columnString(stmt, index: 2),
                assetId: SQLiteDatabase.columnOptionalString(stmt, index: 3),
                versionNumber: SQLiteDatabase.columnInt(stmt, index: 4),
                filePath: SQLiteDatabase.columnString(stmt, index: 5),
                originalFilename: SQLiteDatabase.columnString(stmt, index: 6),
                sha256: SQLiteDatabase.columnString(stmt, index: 7),
                dhash: SQLiteDatabase.columnUInt64(stmt, index: 8),
                width: SQLiteDatabase.columnInt(stmt, index: 9),
                height: SQLiteDatabase.columnInt(stmt, index: 10),
                fileSize: SQLiteDatabase.columnInt64(stmt, index: 11),
                promptUsed: SQLiteDatabase.columnString(stmt, index: 12),
                modelName: SQLiteDatabase.columnOptionalString(stmt, index: 13),
                seed: SQLiteDatabase.columnOptionalString(stmt, index: 14),
                isSelected: SQLiteDatabase.columnBool(stmt, index: 15),
                isRejected: SQLiteDatabase.columnBool(stmt, index: 16),
                rejectionNote: SQLiteDatabase.columnString(stmt, index: 17),
                notes: SQLiteDatabase.columnString(stmt, index: 18),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 19)
            )
        }
    }

    @discardableResult
    public func addW2Candidate(
        projectId: String,
        pageId: String,
        assetId: String? = nil,
        filePath: String,
        originalFilename: String,
        sha256: String = "",
        dhash: UInt64 = 0,
        width: Int = 0,
        height: Int = 0,
        fileSize: Int64 = 0,
        promptUsed: String = "",
        modelName: String? = nil,
        seed: String? = nil,
        notes: String = "",
        autoSelectIfFirst: Bool = false
    ) throws -> W2PageCandidate {
        try db.transaction {
            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(version_number), 0), COUNT(*) FROM w2_page_candidates WHERE page_id = ?;",
                bindings: [pageId]
            ) { stmt in
                (SQLiteDatabase.columnInt(stmt, index: 0), SQLiteDatabase.columnInt(stmt, index: 1))
            }
            let nextVersion = (maxRows.first?.0 ?? 0) + 1
            let existingCount = maxRows.first?.1 ?? 0
            let selectNow = autoSelectIfFirst && existingCount == 0

            let candidate = W2PageCandidate(
                id: UUID().uuidString,
                projectId: projectId,
                pageId: pageId,
                assetId: assetId,
                versionNumber: nextVersion,
                filePath: filePath,
                originalFilename: originalFilename,
                sha256: sha256,
                dhash: dhash,
                width: width,
                height: height,
                fileSize: fileSize,
                promptUsed: promptUsed,
                modelName: modelName,
                seed: seed,
                isSelected: selectNow,
                isRejected: false,
                rejectionNote: "",
                notes: notes
            )

            try db.executeUpdate(
                sql: """
                INSERT INTO w2_page_candidates (
                    id, project_id, page_id, asset_id, version_number, file_path, original_filename,
                    sha256, dhash, width, height, file_size, prompt_used, model_name, seed,
                    is_selected, is_rejected, rejection_note, notes, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    candidate.id, candidate.projectId, candidate.pageId, candidate.assetId,
                    candidate.versionNumber, candidate.filePath, candidate.originalFilename,
                    candidate.sha256, candidate.dhash, candidate.width, candidate.height,
                    candidate.fileSize, candidate.promptUsed, candidate.modelName, candidate.seed,
                    candidate.isSelected ? 1 : 0, 0, candidate.rejectionNote, candidate.notes,
                    candidate.createdAt
                ]
            )

            let now = Date().timeIntervalSince1970
            if selectNow {
                try db.executeUpdate(
                    sql: """
                    UPDATE w2_pages
                    SET selected_candidate_id = ?, image_status = ?, updated_at = ?
                    WHERE id = ?;
                    """,
                    bindings: [candidate.id, W2PageImageStatus.selected.rawValue, now, pageId]
                )
            } else {
                try db.executeUpdate(
                    sql: """
                    UPDATE w2_pages
                    SET image_status = CASE
                        WHEN selected_candidate_id IS NULL OR selected_candidate_id = ''
                        THEN ?
                        ELSE image_status
                    END,
                    updated_at = ?
                    WHERE id = ?;
                    """,
                    bindings: [W2PageImageStatus.candidatesAvailable.rawValue, now, pageId]
                )
            }

            return candidate
        }
    }

    public func selectW2Candidate(pageId: String, candidateId: String) throws {
        try db.transaction {
            let now = Date().timeIntervalSince1970
            try db.executeUpdate(
                sql: "UPDATE w2_page_candidates SET is_selected = 0 WHERE page_id = ?;",
                bindings: [pageId]
            )
            try db.executeUpdate(
                sql: "UPDATE w2_page_candidates SET is_selected = 1, is_rejected = 0 WHERE id = ? AND page_id = ?;",
                bindings: [candidateId, pageId]
            )
            try db.executeUpdate(
                sql: """
                UPDATE w2_pages
                SET selected_candidate_id = ?,
                    image_status = CASE
                        WHEN qc_status = 'pass' THEN 'qc_passed'
                        WHEN qc_status = 'needs_fix' THEN 'qc_flagged'
                        ELSE 'selected'
                    END,
                    updated_at = ?
                WHERE id = ?;
                """,
                bindings: [candidateId, now, pageId]
            )
        }
    }

    public func setW2CandidateRejection(candidateId: String, isRejected: Bool, rejectionNote: String) throws {
        try db.transaction {
            try db.executeUpdate(
                sql: """
                UPDATE w2_page_candidates
                SET is_rejected = ?, rejection_note = ?,
                    is_selected = CASE WHEN ? = 1 THEN 0 ELSE is_selected END
                WHERE id = ?;
                """,
                bindings: [isRejected ? 1 : 0, rejectionNote, isRejected ? 1 : 0, candidateId]
            )

            if isRejected {
                let affectedPages = try db.query(
                    sql: "SELECT id FROM w2_pages WHERE selected_candidate_id = ?;",
                    bindings: [candidateId]
                ) { stmt in
                    SQLiteDatabase.columnString(stmt, index: 0)
                }
                let now = Date().timeIntervalSince1970
                for pageId in affectedPages {
                    let remainingCountRows = try db.query(
                        sql: "SELECT COUNT(*) FROM w2_page_candidates WHERE page_id = ?;",
                        bindings: [pageId]
                    ) { stmt in
                        SQLiteDatabase.columnInt(stmt, index: 0)
                    }
                    let nextStatus: W2PageImageStatus = (remainingCountRows.first ?? 0) > 0 ? .candidatesAvailable : .noCandidates
                    try db.executeUpdate(
                        sql: "UPDATE w2_pages SET selected_candidate_id = NULL, image_status = ?, updated_at = ? WHERE id = ?;",
                        bindings: [nextStatus.rawValue, now, pageId]
                    )
                }
            }
        }
    }

    public func updateW2CandidateNotes(candidateId: String, notes: String) throws {
        try db.executeUpdate(
            sql: "UPDATE w2_page_candidates SET notes = ? WHERE id = ?;",
            bindings: [notes, candidateId]
        )
    }

    // MARK: - QC, Checklists & Exports

    public func fetchW2QCIssues(projectId: String) throws -> [W2QCIssue] {
        try db.query(
            sql: """
            SELECT id, project_id, chapter_id, page_id, priority, title, description, status, created_at, updated_at
            FROM w2_qc_issues
            WHERE project_id = ?
            ORDER BY CASE priority WHEN 'p1' THEN 0 WHEN 'p2' THEN 1 ELSE 2 END, created_at DESC;
            """,
            bindings: [projectId]
        ) { stmt in
            W2QCIssue(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                chapterId: SQLiteDatabase.columnOptionalString(stmt, index: 2),
                pageId: SQLiteDatabase.columnOptionalString(stmt, index: 3),
                priority: W2QCPriority(rawValue: SQLiteDatabase.columnString(stmt, index: 4)) ?? .p2,
                title: SQLiteDatabase.columnString(stmt, index: 5),
                description: SQLiteDatabase.columnString(stmt, index: 6),
                status: W2QCIssueStatus(rawValue: SQLiteDatabase.columnString(stmt, index: 7)) ?? .open,
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 8),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 9)
            )
        }
    }

    public func fetchW2Checklists(projectId: String) throws -> [W2ChecklistItemState] {
        try db.query(
            sql: """
            SELECT id, project_id, category, item_key, label, is_checked, notes, updated_at
            FROM w2_checklists
            WHERE project_id = ?
            ORDER BY category ASC, item_key ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            W2ChecklistItemState(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                category: SQLiteDatabase.columnString(stmt, index: 2),
                itemKey: SQLiteDatabase.columnString(stmt, index: 3),
                label: SQLiteDatabase.columnString(stmt, index: 4),
                isChecked: SQLiteDatabase.columnBool(stmt, index: 5),
                notes: SQLiteDatabase.columnString(stmt, index: 6),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    public func fetchW2Exports(projectId: String) throws -> [W2ExportRecord] {
        try db.query(
            sql: """
            SELECT id, project_id, export_type, output_path, chapter_ids_json, page_count, notes, created_at
            FROM w2_exports
            WHERE project_id = ?
            ORDER BY created_at DESC;
            """,
            bindings: [projectId]
        ) { stmt in
            let chapterIdsRaw = SQLiteDatabase.columnString(stmt, index: 4)
            return W2ExportRecord(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                exportType: W2ExportType(rawValue: SQLiteDatabase.columnString(stmt, index: 2)) ?? .testPdf,
                outputPath: SQLiteDatabase.columnString(stmt, index: 3),
                chapterIds: self.decodeJSON(chapterIdsRaw, as: [String].self, fallback: []),
                pageCount: SQLiteDatabase.columnInt(stmt, index: 5),
                notes: SQLiteDatabase.columnString(stmt, index: 6),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }
}
