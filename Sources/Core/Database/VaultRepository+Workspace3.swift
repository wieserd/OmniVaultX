import Foundation

// MARK: - Workspace 3 Schema & Repository Extensions (Over Real Workspace 1 Data)

extension VaultRepository {

    public func setupWorkspace3Schema() throws {
        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS w3_chapter_guardrails (
                chapter_id TEXT PRIMARY KEY REFERENCES story_chapters(id) ON DELETE CASCADE,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                standard_max_pages INTEGER NOT NULL DEFAULT 12,
                hard_warn_max_pages INTEGER NOT NULL DEFAULT 16,
                over_limit_justification TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w3_beat_specs (
                beat_id TEXT PRIMARY KEY REFERENCES story_beats(id) ON DELETE CASCADE,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                primary_character_id TEXT REFERENCES characters(id) ON DELETE SET NULL,
                secondary_character_ids_json TEXT NOT NULL DEFAULT '[]',
                scene_description TEXT NOT NULL DEFAULT '',
                pose_action TEXT NOT NULL DEFAULT '',
                expression TEXT NOT NULL DEFAULT '',
                camera_shot TEXT NOT NULL DEFAULT '',
                background_preference TEXT NOT NULL DEFAULT 'minimal',
                transition_cut TEXT NOT NULL DEFAULT 'unspecified',
                change_from_previous TEXT NOT NULL DEFAULT '',
                has_multiple_characters_flag INTEGER NOT NULL DEFAULT 0,
                has_props_flag INTEGER NOT NULL DEFAULT 0,
                complex_background_flag INTEGER NOT NULL DEFAULT 0,
                is_spread_splash INTEGER NOT NULL DEFAULT 0,
                prompt_override TEXT,
                special_instructions TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS w3_beat_candidates (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                beat_id TEXT NOT NULL REFERENCES story_beats(id) ON DELETE CASCADE,
                asset_id TEXT REFERENCES assets(id) ON DELETE SET NULL,
                placement_id TEXT REFERENCES story_placements(id) ON DELETE SET NULL,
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

            CREATE INDEX IF NOT EXISTS idx_w3_guardrails_project ON w3_chapter_guardrails(project_id);
            CREATE INDEX IF NOT EXISTS idx_w3_beat_specs_project ON w3_beat_specs(project_id);
            CREATE INDEX IF NOT EXISTS idx_w3_beat_candidates_beat ON w3_beat_candidates(beat_id, version_number);
            CREATE INDEX IF NOT EXISTS idx_w3_beat_candidates_project ON w3_beat_candidates(project_id);
        """)
    }

    // MARK: - JSON Helpers

    private func w3EncodeStringArray(_ array: [String]) -> String {
        guard let data = try? JSONEncoder().encode(array),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    private func w3DecodeStringArray(_ raw: String) -> [String] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }

    // MARK: - Placement In-Place Upgrade Helper

    public func replacePlacementAsset(placementId: String, newAssetId: String) throws {
        try db.executeUpdate(
            sql: "UPDATE story_placements SET asset_id = ? WHERE id = ?;",
            bindings: [newAssetId, placementId]
        )
    }

    // MARK: - Chapter Guardrails

    public func fetchW3ChapterGuardrails(projectId: String) throws -> [W3ChapterGuardrail] {
        try db.query(
            sql: """
            SELECT chapter_id, project_id, standard_max_pages, hard_warn_max_pages,
                   over_limit_justification, updated_at
            FROM w3_chapter_guardrails
            WHERE project_id = ?;
            """,
            bindings: [projectId]
        ) { stmt in
            W3ChapterGuardrail(
                chapterId: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                standardMaxPages: SQLiteDatabase.columnInt(stmt, index: 2),
                hardWarnMaxPages: SQLiteDatabase.columnInt(stmt, index: 3),
                overLimitJustification: SQLiteDatabase.columnString(stmt, index: 4),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 5)
            )
        }
    }

    public func upsertW3ChapterGuardrail(_ guardrail: W3ChapterGuardrail) throws {
        let now = Date().timeIntervalSince1970
        try db.executeUpdate(
            sql: """
            INSERT INTO w3_chapter_guardrails (
                chapter_id, project_id, standard_max_pages, hard_warn_max_pages,
                over_limit_justification, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(chapter_id) DO UPDATE SET
                project_id = excluded.project_id,
                standard_max_pages = excluded.standard_max_pages,
                hard_warn_max_pages = excluded.hard_warn_max_pages,
                over_limit_justification = excluded.over_limit_justification,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                guardrail.chapterId,
                guardrail.projectId,
                guardrail.standardMaxPages,
                guardrail.hardWarnMaxPages,
                guardrail.overLimitJustification,
                now
            ]
        )
    }

    // MARK: - Beat Prompt & Scene Specs

    public func fetchW3BeatSpecs(projectId: String) throws -> [W3BeatSpec] {
        try db.query(
            sql: """
            SELECT beat_id, project_id, primary_character_id, secondary_character_ids_json,
                   scene_description, pose_action, expression, camera_shot,
                   background_preference, transition_cut, change_from_previous,
                   has_multiple_characters_flag, has_props_flag, complex_background_flag,
                   is_spread_splash, prompt_override, special_instructions, updated_at
            FROM w3_beat_specs
            WHERE project_id = ?;
            """,
            bindings: [projectId]
        ) { stmt in
            let secRaw = SQLiteDatabase.columnString(stmt, index: 3)
            let bgRaw = SQLiteDatabase.columnString(stmt, index: 8)
            let cutRaw = SQLiteDatabase.columnString(stmt, index: 9)

            return W3BeatSpec(
                beatId: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                primaryCharacterId: SQLiteDatabase.columnOptionalString(stmt, index: 2),
                secondaryCharacterIds: self.w3DecodeStringArray(secRaw),
                sceneDescription: SQLiteDatabase.columnString(stmt, index: 4),
                poseAction: SQLiteDatabase.columnString(stmt, index: 5),
                expression: SQLiteDatabase.columnString(stmt, index: 6),
                cameraShot: SQLiteDatabase.columnString(stmt, index: 7),
                backgroundPreference: W2BackgroundPreference(rawValue: bgRaw) ?? .minimal,
                transitionCut: W2SceneTransitionCut(rawValue: cutRaw) ?? .unspecified,
                changeFromPrevious: SQLiteDatabase.columnString(stmt, index: 10),
                hasMultipleCharactersFlag: SQLiteDatabase.columnBool(stmt, index: 11),
                hasPropsFlag: SQLiteDatabase.columnBool(stmt, index: 12),
                complexBackgroundFlag: SQLiteDatabase.columnBool(stmt, index: 13),
                isSpreadSplash: SQLiteDatabase.columnBool(stmt, index: 14),
                promptOverride: SQLiteDatabase.columnOptionalString(stmt, index: 15),
                specialInstructions: SQLiteDatabase.columnString(stmt, index: 16),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 17)
            )
        }
    }

    public func upsertW3BeatSpec(_ spec: W3BeatSpec) throws {
        let now = Date().timeIntervalSince1970
        let secJSON = w3EncodeStringArray(spec.secondaryCharacterIds.filter { $0 != spec.primaryCharacterId })

        try db.executeUpdate(
            sql: """
            INSERT INTO w3_beat_specs (
                beat_id, project_id, primary_character_id, secondary_character_ids_json,
                scene_description, pose_action, expression, camera_shot,
                background_preference, transition_cut, change_from_previous,
                has_multiple_characters_flag, has_props_flag, complex_background_flag,
                is_spread_splash, prompt_override, special_instructions, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(beat_id) DO UPDATE SET
                project_id = excluded.project_id,
                primary_character_id = excluded.primary_character_id,
                secondary_character_ids_json = excluded.secondary_character_ids_json,
                scene_description = excluded.scene_description,
                pose_action = excluded.pose_action,
                expression = excluded.expression,
                camera_shot = excluded.camera_shot,
                background_preference = excluded.background_preference,
                transition_cut = excluded.transition_cut,
                change_from_previous = excluded.change_from_previous,
                has_multiple_characters_flag = excluded.has_multiple_characters_flag,
                has_props_flag = excluded.has_props_flag,
                complex_background_flag = excluded.complex_background_flag,
                is_spread_splash = excluded.is_spread_splash,
                prompt_override = excluded.prompt_override,
                special_instructions = excluded.special_instructions,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                spec.beatId, spec.projectId, spec.primaryCharacterId, secJSON,
                spec.sceneDescription, spec.poseAction, spec.expression, spec.cameraShot,
                spec.backgroundPreference.rawValue, spec.transitionCut.rawValue, spec.changeFromPrevious,
                spec.hasMultipleCharactersFlag ? 1 : 0,
                spec.hasPropsFlag ? 1 : 0,
                spec.complexBackgroundFlag ? 1 : 0,
                spec.isSpreadSplash ? 1 : 0,
                spec.promptOverride,
                spec.specialInstructions,
                now
            ]
        )
    }

    // MARK: - Beat Candidates (Non-Destructive Versioning)

    public func fetchW3BeatCandidates(projectId: String) throws -> [W3BeatCandidate] {
        try db.query(
            sql: """
            SELECT id, project_id, beat_id, asset_id, placement_id, version_number,
                   file_path, original_filename, sha256, dhash, width, height, file_size,
                   prompt_used, model_name, seed, is_selected, is_rejected,
                   rejection_note, notes, created_at
            FROM w3_beat_candidates
            WHERE project_id = ?
            ORDER BY beat_id ASC, version_number DESC, created_at DESC;
            """,
            bindings: [projectId]
        ) { stmt in
            W3BeatCandidate(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                beatId: SQLiteDatabase.columnString(stmt, index: 2),
                assetId: SQLiteDatabase.columnOptionalString(stmt, index: 3),
                placementId: SQLiteDatabase.columnOptionalString(stmt, index: 4),
                versionNumber: SQLiteDatabase.columnInt(stmt, index: 5),
                filePath: SQLiteDatabase.columnString(stmt, index: 6),
                originalFilename: SQLiteDatabase.columnString(stmt, index: 7),
                sha256: SQLiteDatabase.columnString(stmt, index: 8),
                dhash: SQLiteDatabase.columnUInt64(stmt, index: 9),
                width: SQLiteDatabase.columnInt(stmt, index: 10),
                height: SQLiteDatabase.columnInt(stmt, index: 11),
                fileSize: SQLiteDatabase.columnInt64(stmt, index: 12),
                promptUsed: SQLiteDatabase.columnString(stmt, index: 13),
                modelName: SQLiteDatabase.columnOptionalString(stmt, index: 14),
                seed: SQLiteDatabase.columnOptionalString(stmt, index: 15),
                isSelected: SQLiteDatabase.columnBool(stmt, index: 16),
                isRejected: SQLiteDatabase.columnBool(stmt, index: 17),
                rejectionNote: SQLiteDatabase.columnString(stmt, index: 18),
                notes: SQLiteDatabase.columnString(stmt, index: 19),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 20)
            )
        }
    }

    @discardableResult
    public func addW3BeatCandidate(
        projectId: String,
        beatId: String,
        assetId: String? = nil,
        placementId: String? = nil,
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
        notes: String = ""
    ) throws -> W3BeatCandidate {
        try db.transaction {
            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(version_number), 0) FROM w3_beat_candidates WHERE beat_id = ?;",
                bindings: [beatId]
            ) { stmt in
                SQLiteDatabase.columnInt(stmt, index: 0)
            }
            let nextVersion = (maxRows.first ?? 0) + 1

            let candidate = W3BeatCandidate(
                id: UUID().uuidString,
                projectId: projectId,
                beatId: beatId,
                assetId: assetId,
                placementId: placementId,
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
                isSelected: false,
                isRejected: false,
                rejectionNote: "",
                notes: notes
            )

            try db.executeUpdate(
                sql: """
                INSERT INTO w3_beat_candidates (
                    id, project_id, beat_id, asset_id, placement_id, version_number,
                    file_path, original_filename, sha256, dhash, width, height, file_size,
                    prompt_used, model_name, seed, is_selected, is_rejected,
                    rejection_note, notes, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    candidate.id, candidate.projectId, candidate.beatId,
                    candidate.assetId, candidate.placementId, candidate.versionNumber,
                    candidate.filePath, candidate.originalFilename, candidate.sha256,
                    candidate.dhash, candidate.width, candidate.height, candidate.fileSize,
                    candidate.promptUsed, candidate.modelName, candidate.seed,
                    0, 0, candidate.rejectionNote, candidate.notes, candidate.createdAt
                ]
            )
            return candidate
        }
    }

    public func selectW3BeatCandidate(
        beatId: String,
        candidateId: String,
        assetId: String? = nil,
        placementId: String? = nil
    ) throws {
        try db.transaction {
            try db.executeUpdate(
                sql: "UPDATE w3_beat_candidates SET is_selected = 0 WHERE beat_id = ?;",
                bindings: [beatId]
            )
            try db.executeUpdate(
                sql: """
                UPDATE w3_beat_candidates
                SET is_selected = 1,
                    is_rejected = 0,
                    asset_id = COALESCE(?, asset_id),
                    placement_id = COALESCE(?, placement_id)
                WHERE id = ? AND beat_id = ?;
                """,
                bindings: [assetId, placementId, candidateId, beatId]
            )
        }
    }

    public func setW3BeatCandidateRejection(
        candidateId: String,
        isRejected: Bool,
        rejectionNote: String
    ) throws {
        try db.executeUpdate(
            sql: """
            UPDATE w3_beat_candidates
            SET is_rejected = ?,
                rejection_note = ?,
                is_selected = CASE WHEN ? = 1 THEN 0 ELSE is_selected END
            WHERE id = ?;
            """,
            bindings: [isRejected ? 1 : 0, rejectionNote, isRejected ? 1 : 0, candidateId]
        )
    }

    public func updateW3BeatCandidateNotes(candidateId: String, notes: String) throws {
        try db.executeUpdate(
            sql: "UPDATE w3_beat_candidates SET notes = ? WHERE id = ?;",
            bindings: [notes, candidateId]
        )
    }
}
