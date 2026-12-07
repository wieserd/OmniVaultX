import Foundation
import SQLite3

public final class VaultRepository: @unchecked Sendable {
    public let databasePath: String
    let db: SQLiteDatabase

    public static func defaultStorageDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = appSupport.appendingPathComponent("OmniVaultX", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func defaultManagedVaultDirectory() -> URL {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures", isDirectory: true)
        return pictures.appendingPathComponent("OmniVaultX_Vault", isDirectory: true)
    }

    public init(databasePath: String? = nil) throws {
        let resolvedPath = databasePath ?? Self.defaultStorageDirectory().appendingPathComponent("omnivaultx.sqlite").path
        self.databasePath = resolvedPath
        let parentDir = URL(fileURLWithPath: resolvedPath).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        self.db = try SQLiteDatabase(path: resolvedPath)
        try setupSchema()
        try seedStarterDataIfEmpty()
        try backfillOrphanProjectIdsIfNeeded()
    }

    // MARK: - Online Backup & Live Restore

    public func backupDatabase(toPath destinationPath: String) throws {
        try db.backup(toPath: destinationPath)
    }

    @discardableResult
    public func restoreDatabase(fromPath sourcePath: String, safetyBackupDirectory: URL) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: safetyBackupDirectory, withIntermediateDirectories: true)

        let timestamp = DatabaseBackupEngine.formattedTimestamp(for: Date())
        let safetyName = "omnivaultx_pre_restore_\(timestamp).sqlite"
        let safetyURL = DatabaseBackupEngine.uniqueFileURL(in: safetyBackupDirectory, preferredFilename: safetyName)
        let tempURL = safetyBackupDirectory.appendingPathComponent(".\(UUID().uuidString)_prerestore.tmp.sqlite")

        do {
            try db.backup(toPath: tempURL.path)
            if fm.fileExists(atPath: safetyURL.path) {
                _ = try fm.replaceItemAt(safetyURL, withItemAt: tempURL)
            } else {
                try fm.moveItem(at: tempURL, to: safetyURL)
            }
        } catch {
            try? fm.removeItem(at: tempURL)
            throw error
        }

        try db.restore(fromPath: sourcePath)
        try setupSchema()
        try ensureCanonicalTagsSeeded()
        try backfillOrphanProjectIdsIfNeeded()
        return safetyURL
    }

    public struct DatabaseStorageStats: Equatable, Sendable {
        public let mainBytes: Int64
        public let walBytes: Int64
        public let shmBytes: Int64
        public var totalBytes: Int64 { mainBytes + walBytes + shmBytes }

        public init(mainBytes: Int64, walBytes: Int64, shmBytes: Int64) {
            self.mainBytes = mainBytes
            self.walBytes = walBytes
            self.shmBytes = shmBytes
        }
    }

    public func databaseStorageStats() -> DatabaseStorageStats {
        let fm = FileManager.default
        func size(of path: String) -> Int64 {
            guard let attrs = try? fm.attributesOfItem(atPath: path),
                  let num = attrs[.size] as? NSNumber else { return 0 }
            return num.int64Value
        }
        return DatabaseStorageStats(
            mainBytes: size(of: databasePath),
            walBytes: size(of: databasePath + "-wal"),
            shmBytes: size(of: databasePath + "-shm")
        )
    }

    @discardableResult
    public func optimizeDatabase() throws -> (beforeBytes: Int64, afterBytes: Int64) {
        let before = databaseStorageStats().totalBytes
        try db.execute(sql: "PRAGMA wal_checkpoint(TRUNCATE);")
        try db.execute(sql: "VACUUM;")
        try db.execute(sql: "PRAGMA optimize;")
        try db.execute(sql: "PRAGMA wal_checkpoint(TRUNCATE);")
        let after = databaseStorageStats().totalBytes
        return (before, after)
    }

    // MARK: - Schema & Seeding

    private func setupSchema() throws {
        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS projects (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                volume TEXT NOT NULL DEFAULT 'Vol. 01',
                status TEXT NOT NULL DEFAULT 'ACTIVE',
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS characters (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                species TEXT NOT NULL DEFAULT '',
                role TEXT NOT NULL DEFAULT '',
                notes TEXT NOT NULL DEFAULT '',
                portrait_asset_id TEXT,
                project_id TEXT REFERENCES projects(id) ON DELETE CASCADE,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS tags (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL UNIQUE COLLATE NOCASE,
                category TEXT NOT NULL DEFAULT 'general',
                is_pinned INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS assets (
                id TEXT PRIMARY KEY,
                short_id TEXT NOT NULL,
                filename TEXT NOT NULL,
                file_path TEXT NOT NULL,
                original_filename TEXT NOT NULL,
                original_sha256 TEXT NOT NULL,
                current_sha256 TEXT NOT NULL,
                pixel_hash TEXT NOT NULL,
                dhash INTEGER NOT NULL DEFAULT 0,
                width INTEGER NOT NULL DEFAULT 0,
                height INTEGER NOT NULL DEFAULT 0,
                file_size INTEGER NOT NULL DEFAULT 0,
                file_extension TEXT NOT NULL DEFAULT 'png',
                character_id TEXT REFERENCES characters(id) ON DELETE SET NULL,
                project_id TEXT REFERENCES projects(id) ON DELETE SET NULL,
                story_chapter TEXT,
                rating INTEGER NOT NULL DEFAULT 0,
                prompt TEXT,
                negative_prompt TEXT,
                model_name TEXT,
                seed TEXT,
                source_tool TEXT NOT NULL DEFAULT 'Manual',
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS asset_tags (
                asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
                tag_name TEXT NOT NULL,
                PRIMARY KEY (asset_id, tag_name)
            );

            CREATE TABLE IF NOT EXISTS asset_secondary_characters (
                asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
                character_id TEXT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
                PRIMARY KEY (asset_id, character_id)
            );

            CREATE TABLE IF NOT EXISTS story_chapters (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                color_hex TEXT NOT NULL DEFAULT '#A52338',
                purpose TEXT NOT NULL DEFAULT '',
                target_pages INTEGER NOT NULL DEFAULT 10,
                dialogue_ideas TEXT NOT NULL DEFAULT '',
                affinity_file_path TEXT,
                chapter_pdf_path TEXT,
                is_lettering_complete INTEGER NOT NULL DEFAULT 0,
                lettered_pages_override INTEGER,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS story_beats (
                id TEXT PRIMARY KEY,
                chapter_id TEXT NOT NULL REFERENCES story_chapters(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                sort_order INTEGER NOT NULL,
                target_pages INTEGER NOT NULL DEFAULT 4,
                is_required INTEGER NOT NULL DEFAULT 1,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS story_placements (
                id TEXT PRIMARY KEY,
                beat_id TEXT NOT NULL REFERENCES story_beats(id) ON DELETE CASCADE,
                asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE CASCADE,
                sort_order INTEGER NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                is_speech_bubble_done INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS story_scratchpad_ideas (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                title TEXT NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                estimated_pages INTEGER NOT NULL DEFAULT 2,
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_story_scratchpad_project_order
                ON story_scratchpad_ideas(project_id, sort_order);

            CREATE TABLE IF NOT EXISTS project_story_motifs (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                label TEXT NOT NULL,
                match_tags TEXT NOT NULL DEFAULT '[]',
                match_in_notes_and_prompts INTEGER NOT NULL DEFAULT 1,
                min_per_chapter INTEGER,
                max_per_chapter INTEGER,
                max_gap_chapters INTEGER,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS story_audit_dismissals (
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                finding_key TEXT NOT NULL,
                created_at REAL NOT NULL,
                PRIMARY KEY (project_id, finding_key)
            );

            CREATE TABLE IF NOT EXISTS vault_duplicate_dismissals (
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                cluster_key TEXT NOT NULL,
                created_at REAL NOT NULL,
                PRIMARY KEY (project_id, cluster_key)
            );

            CREATE TABLE IF NOT EXISTS character_tag_quotas (
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                character_id TEXT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
                tag_name TEXT NOT NULL,
                required_count INTEGER NOT NULL,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL,
                PRIMARY KEY (project_id, character_id, tag_name)
            );

            CREATE TABLE IF NOT EXISTS story_quotas (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                chapter_id TEXT REFERENCES story_chapters(id) ON DELETE CASCADE,
                character_id TEXT REFERENCES characters(id) ON DELETE CASCADE,
                tag_name TEXT,
                required_count INTEGER NOT NULL,
                lead_only INTEGER NOT NULL DEFAULT 0,
                note TEXT NOT NULL DEFAULT '',
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS project_publish_plans (
                project_id TEXT PRIMARY KEY REFERENCES projects(id) ON DELETE CASCADE,
                planned_publish_at REAL,
                target_pages_override INTEGER,
                planned_off_days INTEGER NOT NULL DEFAULT 0,
                missing_art_rate_override REAL,
                unfinished_art_rate_override REAL,
                speech_bubbles_rate_override REAL,
                cover_proof_days_override REAL,
                print_upload_days_override REAL,
                contingency_pct_override REAL,
                working_weekdays_mask_override INTEGER,
                is_cover_proof_done INTEGER NOT NULL DEFAULT 0,
                is_print_buffer_done INTEGER NOT NULL DEFAULT 0,
                is_copyright_verified INTEGER NOT NULL DEFAULT 0,
                is_proof_ordered INTEGER NOT NULL DEFAULT 0,
                is_proof_approved INTEGER NOT NULL DEFAULT 0,
                trim_preset_id TEXT NOT NULL DEFAULT 'graphic_novel_6x9',
                trim_width_mm REAL NOT NULL DEFAULT 152.4,
                trim_height_mm REAL NOT NULL DEFAULT 228.6,
                bleed_mm REAL NOT NULL DEFAULT 3.175,
                safe_margin_mm REAL NOT NULL DEFAULT 6.35,
                paper_stock_preset_id TEXT NOT NULL DEFAULT 'ingram_color_70',
                paper_caliper_mm_per_page REAL NOT NULL DEFAULT 0.0596,
                cover_thickness_mm REAL NOT NULL DEFAULT 0.25,
                page_count_source TEXT NOT NULL DEFAULT 'target_pages',
                front_cover_path TEXT,
                back_cover_path TEXT,
                full_wrap_cover_path TEXT,
                isbn13 TEXT NOT NULL DEFAULT '',
                edition TEXT NOT NULL DEFAULT 'First Edition',
                author_name TEXT NOT NULL DEFAULT '',
                publisher_name TEXT NOT NULL DEFAULT '',
                list_price TEXT NOT NULL DEFAULT '',
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS publish_export_history (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                output_path TEXT NOT NULL,
                filename TEXT NOT NULL,
                merged_chapter_count INTEGER NOT NULL,
                total_page_count INTEGER NOT NULL,
                file_size INTEGER NOT NULL,
                icc_profile_name TEXT NOT NULL,
                engine_used TEXT NOT NULL,
                exported_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS production_activity_log (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
                activity_type TEXT NOT NULL,
                day_key TEXT NOT NULL,
                delta INTEGER NOT NULL,
                asset_id TEXT,
                chapter_id TEXT,
                created_at REAL NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_assets_original_sha ON assets(original_sha256);
            CREATE INDEX IF NOT EXISTS idx_assets_current_sha ON assets(current_sha256);
            CREATE INDEX IF NOT EXISTS idx_assets_pixel_hash ON assets(pixel_hash);
            CREATE INDEX IF NOT EXISTS idx_assets_character_id ON assets(character_id);
            CREATE INDEX IF NOT EXISTS idx_asset_sec_chars_asset ON asset_secondary_characters(asset_id);
            CREATE INDEX IF NOT EXISTS idx_asset_sec_chars_char ON asset_secondary_characters(character_id);
            CREATE INDEX IF NOT EXISTS idx_story_chapters_project ON story_chapters(project_id);
            CREATE INDEX IF NOT EXISTS idx_story_beats_chapter ON story_beats(chapter_id);
            CREATE INDEX IF NOT EXISTS idx_story_placements_beat ON story_placements(beat_id);
            CREATE INDEX IF NOT EXISTS idx_story_placements_asset ON story_placements(asset_id);
            CREATE INDEX IF NOT EXISTS idx_story_motifs_project ON project_story_motifs(project_id);
            CREATE INDEX IF NOT EXISTS idx_story_dismissals_project ON story_audit_dismissals(project_id);
            CREATE INDEX IF NOT EXISTS idx_vault_dup_dismissals_project ON vault_duplicate_dismissals(project_id);
            CREATE INDEX IF NOT EXISTS idx_char_tag_quotas_project ON character_tag_quotas(project_id);
            CREATE INDEX IF NOT EXISTS idx_char_tag_quotas_char ON character_tag_quotas(character_id);
            CREATE INDEX IF NOT EXISTS idx_story_quotas_project ON story_quotas(project_id);
            CREATE INDEX IF NOT EXISTS idx_story_quotas_chapter ON story_quotas(chapter_id);
            CREATE INDEX IF NOT EXISTS idx_story_quotas_character ON story_quotas(character_id);
            CREATE INDEX IF NOT EXISTS idx_publish_export_history_project ON publish_export_history(project_id);
            CREATE INDEX IF NOT EXISTS idx_prod_activity_project_day ON production_activity_log(project_id, day_key);
        """)
        try migrateSchemaIfNeeded()
        try setupWorkspace2Schema()
        try setupWorkspace3Schema()
        try setupSceneLabSchema()
    }

    private func migrateSchemaIfNeeded() throws {
        let chapterCols = try db.query(sql: "PRAGMA table_info(story_chapters);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1).lowercased()
        }
        let chapterColSet = Set(chapterCols)
        if !chapterColSet.contains("affinity_file_path") {
            try db.execute(sql: "ALTER TABLE story_chapters ADD COLUMN affinity_file_path TEXT;")
        }
        if !chapterColSet.contains("chapter_pdf_path") {
            try db.execute(sql: "ALTER TABLE story_chapters ADD COLUMN chapter_pdf_path TEXT;")
        }
        if !chapterColSet.contains("is_lettering_complete") {
            try db.execute(sql: "ALTER TABLE story_chapters ADD COLUMN is_lettering_complete INTEGER NOT NULL DEFAULT 0;")
        }
        if !chapterColSet.contains("lettered_pages_override") {
            try db.execute(sql: "ALTER TABLE story_chapters ADD COLUMN lettered_pages_override INTEGER;")
        }

        let characterCols = try db.query(sql: "PRAGMA table_info(characters);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1).lowercased()
        }
        if !Set(characterCols).contains("project_id") {
            try db.execute(sql: "ALTER TABLE characters ADD COLUMN project_id TEXT;")
        }

        let placementCols = try db.query(sql: "PRAGMA table_info(story_placements);") { stmt in
            SQLiteDatabase.columnString(stmt, index: 1).lowercased()
        }
        if !Set(placementCols).contains("is_speech_bubble_done") {
            try db.execute(sql: "ALTER TABLE story_placements ADD COLUMN is_speech_bubble_done INTEGER NOT NULL DEFAULT 0;")
        }

        try db.execute(sql: """
            CREATE INDEX IF NOT EXISTS idx_characters_project_id ON characters(project_id);
            CREATE INDEX IF NOT EXISTS idx_assets_project_id ON assets(project_id);
        """)
    }

    private func backfillOrphanProjectIdsIfNeeded() throws {
        let rows = try db.query(sql: "SELECT id FROM projects ORDER BY created_at ASC LIMIT 1;") { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        guard let defaultProjectId = rows.first, !defaultProjectId.isEmpty else { return }

        try db.transaction {
            try db.executeUpdate(
                sql: "UPDATE characters SET project_id = ? WHERE project_id IS NULL OR project_id = '';",
                bindings: [defaultProjectId]
            )
            try db.executeUpdate(
                sql: "UPDATE assets SET project_id = ? WHERE project_id IS NULL OR project_id = '';",
                bindings: [defaultProjectId]
            )
        }
    }

    private func seedStarterDataIfEmpty() throws {
        let projectCountRows = try db.query(sql: "SELECT COUNT(*) FROM projects;") { stmt in
            SQLiteDatabase.columnInt(stmt, index: 0)
        }
        if (projectCountRows.first ?? 0) == 0 {
            let now = Date().timeIntervalSince1970
            try db.executeUpdate(
                sql: "INSERT INTO projects (id, name, volume, status, created_at) VALUES (?, ?, ?, ?, ?);",
                bindings: [UUID().uuidString, "Crimson Nocturne", "Vol. 01", "ACTIVE", now]
            )
        }

        try ensureCanonicalTagsSeeded()
    }

    private func ensureCanonicalTagsSeeded() throws {
        let now = Date().timeIntervalSince1970
        let allCanonical = TagTaxonomy.allCanonicalTags
        try db.transaction {
            for (idx, item) in allCanonical.enumerated() {
                let primaryCategory = TagTaxonomy.category(forTagName: item.name)?.id ?? item.categoryId
                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO tags (id, name, category, is_pinned, created_at) VALUES (?, ?, ?, 0, ?);",
                    bindings: [UUID().uuidString, item.name, primaryCategory, now + Double(idx) * 0.0001]
                )
                try db.executeUpdate(
                    sql: "UPDATE tags SET category = ? WHERE name = ? COLLATE NOCASE AND category != ?;",
                    bindings: [primaryCategory, item.name, primaryCategory]
                )
            }
        }
    }

    // MARK: - Projects

    public func fetchProjects() throws -> [ComicProject] {
        try db.query(sql: "SELECT id, name, volume, status, created_at FROM projects ORDER BY created_at ASC;") { stmt in
            ComicProject(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                name: SQLiteDatabase.columnString(stmt, index: 1),
                volume: SQLiteDatabase.columnString(stmt, index: 2),
                status: SQLiteDatabase.columnString(stmt, index: 3),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 4)
            )
        }
    }

    @discardableResult
    public func createProject(name: String, volume: String = "Vol. 01", status: String = "ACTIVE") throws -> ComicProject {
        let project = ComicProject(id: UUID().uuidString, name: name, volume: volume, status: status)
        try db.executeUpdate(
            sql: "INSERT INTO projects (id, name, volume, status, created_at) VALUES (?, ?, ?, ?, ?);",
            bindings: [project.id, project.name, project.volume, project.status, project.createdAt]
        )
        return project
    }

    public func deleteProject(id: String) throws {
        try db.transaction {
            try db.executeUpdate(sql: "DELETE FROM production_activity_log WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM publish_export_history WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM project_publish_plans WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM character_tag_quotas WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM vault_duplicate_dismissals WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM story_audit_dismissals WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM project_story_motifs WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM story_chapters WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM characters WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM assets WHERE project_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM projects WHERE id = ?;", bindings: [id])
        }
    }

    public func fetchProjectAssetCounts() throws -> [String: Int] {
        let rows = try db.query(
            sql: "SELECT project_id, COUNT(*) FROM assets WHERE project_id IS NOT NULL AND project_id != '' GROUP BY project_id;"
        ) { stmt in
            (SQLiteDatabase.columnString(stmt, index: 0), SQLiteDatabase.columnInt(stmt, index: 1))
        }
        return Dictionary(rows, uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Characters

    public func fetchCharacters(projectId: String? = nil) throws -> [VaultCharacter] {
        let sql: String
        let bindings: [Any?]
        if let projectId, !projectId.isEmpty {
            sql = "SELECT id, name, species, role, notes, portrait_asset_id, project_id, created_at FROM characters WHERE project_id = ? ORDER BY name COLLATE NOCASE ASC;"
            bindings = [projectId]
        } else {
            sql = "SELECT id, name, species, role, notes, portrait_asset_id, project_id, created_at FROM characters ORDER BY name COLLATE NOCASE ASC;"
            bindings = []
        }

        return try db.query(sql: sql, bindings: bindings) { stmt in
            VaultCharacter(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                name: SQLiteDatabase.columnString(stmt, index: 1),
                species: SQLiteDatabase.columnString(stmt, index: 2),
                role: SQLiteDatabase.columnString(stmt, index: 3),
                notes: SQLiteDatabase.columnString(stmt, index: 4),
                portraitAssetId: SQLiteDatabase.columnOptionalString(stmt, index: 5),
                projectId: SQLiteDatabase.columnOptionalString(stmt, index: 6),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    @discardableResult
    public func createCharacter(
        projectId: String? = nil,
        name: String,
        species: String = "",
        role: String = "",
        notes: String = ""
    ) throws -> VaultCharacter {
        let char = VaultCharacter(
            id: UUID().uuidString,
            name: name,
            species: species,
            role: role,
            notes: notes,
            projectId: projectId
        )
        try db.executeUpdate(
            sql: "INSERT INTO characters (id, name, species, role, notes, portrait_asset_id, project_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?);",
            bindings: [char.id, char.name, char.species, char.role, char.notes, nil, char.projectId, char.createdAt]
        )
        return char
    }

    public func updateCharacter(_ character: VaultCharacter) throws {
        try db.executeUpdate(
            sql: "UPDATE characters SET name = ?, species = ?, role = ?, notes = ?, portrait_asset_id = ? WHERE id = ?;",
            bindings: [character.name, character.species, character.role, character.notes, character.portraitAssetId, character.id]
        )
    }

    public func deleteCharacter(id: String) throws {
        try db.transaction {
            try db.executeUpdate(sql: "UPDATE assets SET character_id = NULL WHERE character_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM asset_secondary_characters WHERE character_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM character_tag_quotas WHERE character_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE character_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM characters WHERE id = ?;", bindings: [id])
        }
    }

    // MARK: - Character Tag Quotas

    public func fetchCharacterTagQuotas(projectId: String) throws -> [CharacterTagQuota] {
        try db.query(
            sql: """
            SELECT project_id, character_id, tag_name, required_count, created_at, updated_at
            FROM character_tag_quotas
            WHERE project_id = ?
            ORDER BY character_id ASC, tag_name COLLATE NOCASE ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            CharacterTagQuota(
                projectId: SQLiteDatabase.columnString(stmt, index: 0),
                characterId: SQLiteDatabase.columnString(stmt, index: 1),
                tagName: SQLiteDatabase.columnString(stmt, index: 2),
                requiredCount: SQLiteDatabase.columnInt(stmt, index: 3),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 4),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 5)
            )
        }
    }

    public func setCharacterTagQuota(
        projectId: String,
        characterId: String,
        tagName: String,
        requiredCount: Int
    ) throws {
        try batchSetCharacterTagQuotas(
            projectId: projectId,
            characterIds: [characterId],
            tagCounts: [(tagName: tagName, requiredCount: requiredCount)]
        )
    }

    public func batchSetCharacterTagQuotas(
        projectId: String,
        characterIds: [String],
        tagCounts: [(tagName: String, requiredCount: Int)]
    ) throws {
        guard !characterIds.isEmpty, !tagCounts.isEmpty else { return }
        let now = Date().timeIntervalSince1970

        try db.transaction {
            for rawItem in tagCounts {
                let trimmed = rawItem.tagName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let canonicalName = TagTaxonomy.category(forTagName: trimmed)?
                    .tags.first(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
                    ?? trimmed

                for charId in characterIds {
                    if rawItem.requiredCount <= 0 {
                        try db.executeUpdate(
                            sql: "DELETE FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE;",
                            bindings: [projectId, charId, canonicalName]
                        )
                    } else {
                        let existingCreated = try db.query(
                            sql: "SELECT created_at FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE LIMIT 1;",
                            bindings: [projectId, charId, canonicalName]
                        ) { SQLiteDatabase.columnDouble($0, index: 0) }
                        let created = existingCreated.first ?? now
                        try db.executeUpdate(
                            sql: "DELETE FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE;",
                            bindings: [projectId, charId, canonicalName]
                        )
                        try db.executeUpdate(
                            sql: """
                            INSERT INTO character_tag_quotas (
                                project_id, character_id, tag_name, required_count, created_at, updated_at
                            ) VALUES (?, ?, ?, ?, ?, ?);
                            """,
                            bindings: [projectId, charId, canonicalName, rawItem.requiredCount, created, now]
                        )
                    }
                }
            }
        }
    }

    @discardableResult
    public func copyCharacterTagQuotas(
        projectId: String,
        fromCharacterId sourceCharacterId: String,
        toCharacterIds: [String],
        replaceExisting: Bool
    ) throws -> Int {
        let targets = toCharacterIds.filter { $0 != sourceCharacterId }
        guard !targets.isEmpty else { return 0 }

        return try db.transaction {
            let sourceRows = try db.query(
                sql: "SELECT tag_name, required_count FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND required_count > 0;",
                bindings: [projectId, sourceCharacterId]
            ) { stmt in
                (SQLiteDatabase.columnString(stmt, index: 0), SQLiteDatabase.columnInt(stmt, index: 1))
            }

            let now = Date().timeIntervalSince1970
            var copiedCount = 0

            for targetId in targets {
                if replaceExisting {
                    try db.executeUpdate(
                        sql: "DELETE FROM character_tag_quotas WHERE project_id = ? AND character_id = ?;",
                        bindings: [projectId, targetId]
                    )
                }

                for (tagName, count) in sourceRows {
                    try db.executeUpdate(
                        sql: "DELETE FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE;",
                        bindings: [projectId, targetId, tagName]
                    )
                    try db.executeUpdate(
                        sql: """
                        INSERT INTO character_tag_quotas (
                            project_id, character_id, tag_name, required_count, created_at, updated_at
                        ) VALUES (?, ?, ?, ?, ?, ?);
                        """,
                        bindings: [projectId, targetId, tagName, count, now, now]
                    )
                    copiedCount += 1
                }
            }
            return copiedCount
        }
    }

    // MARK: - Tags

    public func fetchTags() throws -> [VaultTag] {
        try db.query(
            sql: "SELECT id, name, category, is_pinned, created_at FROM tags ORDER BY category ASC, name COLLATE NOCASE ASC;"
        ) { stmt in
            VaultTag(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                name: SQLiteDatabase.columnString(stmt, index: 1),
                category: SQLiteDatabase.columnString(stmt, index: 2),
                isPinned: SQLiteDatabase.columnBool(stmt, index: 3),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 4)
            )
        }
    }

    @discardableResult
    public func ensureTag(name: String, category: String = "custom") throws -> VaultTag {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedCategory = TagTaxonomy.category(forTagName: trimmed)?.id ?? (category.isEmpty ? "custom" : category)

        let existing = try db.query(
            sql: "SELECT id, name, category, is_pinned, created_at FROM tags WHERE name = ? COLLATE NOCASE LIMIT 1;",
            bindings: [trimmed]
        ) { stmt in
            VaultTag(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                name: SQLiteDatabase.columnString(stmt, index: 1),
                category: SQLiteDatabase.columnString(stmt, index: 2),
                isPinned: SQLiteDatabase.columnBool(stmt, index: 3),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 4)
            )
        }
        if let found = existing.first {
            return found
        }

        let tag = VaultTag(id: UUID().uuidString, name: trimmed, category: resolvedCategory, isPinned: false)
        try db.executeUpdate(
            sql: "INSERT INTO tags (id, name, category, is_pinned, created_at) VALUES (?, ?, ?, 0, ?);",
            bindings: [tag.id, tag.name, tag.category, tag.createdAt]
        )
        return tag
    }

    public func deleteTag(name: String) throws {
        try db.transaction {
            try db.executeUpdate(sql: "DELETE FROM asset_tags WHERE tag_name = ? COLLATE NOCASE;", bindings: [name])
            try db.executeUpdate(sql: "DELETE FROM character_tag_quotas WHERE tag_name = ? COLLATE NOCASE;", bindings: [name])
            try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE tag_name = ? COLLATE NOCASE;", bindings: [name])
            try db.executeUpdate(sql: "DELETE FROM tags WHERE name = ? COLLATE NOCASE;", bindings: [name])
        }
    }

    @discardableResult
    public func mergeTag(
        sourceName: String,
        targetName: String,
        targetCategory: String? = nil
    ) throws -> (affectedAssetIds: [String], removedSourceTag: Bool) {
        let sourceClean = sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetClean = targetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceClean.isEmpty,
              !targetClean.isEmpty,
              sourceClean.caseInsensitiveCompare(targetClean) != .orderedSame else {
            return ([], false)
        }

        return try db.transaction {
            let targetCatDef = TagTaxonomy.category(forTagName: targetClean)
            let canonicalTargetName = targetCatDef?.tags.first(where: { $0.caseInsensitiveCompare(targetClean) == .orderedSame }) ?? targetClean
            let ensuredTarget = try ensureTag(
                name: canonicalTargetName,
                category: targetCatDef?.id ?? targetCategory ?? "custom"
            )
            let resolvedTargetCat = targetCatDef?.id ?? ensuredTarget.category

            let allTagCategories = Dictionary(
                try fetchTags().map { ($0.name.lowercased(), $0.category) },
                uniquingKeysWith: { first, _ in first }
            )

            let affectedIds = try db.query(
                sql: "SELECT DISTINCT asset_id FROM asset_tags WHERE tag_name = ? COLLATE NOCASE;",
                bindings: [sourceClean]
            ) { stmt in
                SQLiteDatabase.columnString(stmt, index: 0)
            }

            let now = Date().timeIntervalSince1970
            let isTargetSingleSelect = TagTaxonomy.isSingleSelect(categoryId: resolvedTargetCat)

            for assetId in affectedIds {
                try db.executeUpdate(
                    sql: "DELETE FROM asset_tags WHERE asset_id = ? AND tag_name = ? COLLATE NOCASE;",
                    bindings: [assetId, sourceClean]
                )

                if isTargetSingleSelect {
                    let currentTags = try db.query(
                        sql: "SELECT tag_name FROM asset_tags WHERE asset_id = ?;",
                        bindings: [assetId]
                    ) { stmt in
                        SQLiteDatabase.columnString(stmt, index: 0)
                    }
                    for existing in currentTags where existing.caseInsensitiveCompare(ensuredTarget.name) != .orderedSame {
                        let existingCat = TagTaxonomy.category(forTagName: existing)?.id
                            ?? allTagCategories[existing.lowercased()]
                            ?? "custom"
                        if existingCat.caseInsensitiveCompare(resolvedTargetCat) == .orderedSame {
                            try db.executeUpdate(
                                sql: "DELETE FROM asset_tags WHERE asset_id = ? AND tag_name = ? COLLATE NOCASE;",
                                bindings: [assetId, existing]
                            )
                        }
                    }
                }

                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO asset_tags (asset_id, tag_name) VALUES (?, ?);",
                    bindings: [assetId, ensuredTarget.name]
                )
                try db.executeUpdate(
                    sql: "UPDATE assets SET updated_at = ? WHERE id = ?;",
                    bindings: [now, assetId]
                )
            }

            let quotaRows = try db.query(
                sql: "SELECT project_id, character_id, required_count, created_at FROM character_tag_quotas WHERE tag_name = ? COLLATE NOCASE;",
                bindings: [sourceClean]
            ) { stmt in
                (
                    SQLiteDatabase.columnString(stmt, index: 0),
                    SQLiteDatabase.columnString(stmt, index: 1),
                    SQLiteDatabase.columnInt(stmt, index: 2),
                    SQLiteDatabase.columnDouble(stmt, index: 3)
                )
            }
            for (projId, charId, reqCount, createdAt) in quotaRows {
                let existingTarget = try db.query(
                    sql: "SELECT required_count FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE LIMIT 1;",
                    bindings: [projId, charId, ensuredTarget.name]
                ) { SQLiteDatabase.columnInt($0, index: 0) }
                let mergedCount = max(reqCount, existingTarget.first ?? 0)
                try db.executeUpdate(
                    sql: "DELETE FROM character_tag_quotas WHERE project_id = ? AND character_id = ? AND tag_name = ? COLLATE NOCASE;",
                    bindings: [projId, charId, ensuredTarget.name]
                )
                try db.executeUpdate(
                    sql: """
                    INSERT INTO character_tag_quotas (
                        project_id, character_id, tag_name, required_count, created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?);
                    """,
                    bindings: [projId, charId, ensuredTarget.name, mergedCount, createdAt, now]
                )
            }
            try db.executeUpdate(
                sql: "DELETE FROM character_tag_quotas WHERE tag_name = ? COLLATE NOCASE;",
                bindings: [sourceClean]
            )

            let storyQuotaRows = try db.query(
                sql: """
                SELECT id, project_id, chapter_id, character_id, required_count, lead_only, note, created_at
                FROM story_quotas
                WHERE tag_name = ? COLLATE NOCASE;
                """,
                bindings: [sourceClean]
            ) { stmt in
                (
                    SQLiteDatabase.columnString(stmt, index: 0),
                    SQLiteDatabase.columnString(stmt, index: 1),
                    SQLiteDatabase.columnOptionalString(stmt, index: 2),
                    SQLiteDatabase.columnOptionalString(stmt, index: 3),
                    SQLiteDatabase.columnInt(stmt, index: 4),
                    SQLiteDatabase.columnInt(stmt, index: 5) != 0,
                    SQLiteDatabase.columnString(stmt, index: 6),
                    SQLiteDatabase.columnDouble(stmt, index: 7)
                )
            }
            for (srcId, projId, chapterId, charId, reqCount, leadOnly, noteText, srcCreatedAt) in storyQuotaRows {
                let existingTargets = try db.query(
                    sql: """
                    SELECT id, required_count, note, created_at
                    FROM story_quotas
                    WHERE project_id = ?
                      AND COALESCE(chapter_id, '') = ?
                      AND COALESCE(character_id, '') = ?
                      AND COALESCE(LOWER(tag_name), '') = ?
                      AND lead_only = ?
                    LIMIT 1;
                    """,
                    bindings: [projId, chapterId ?? "", charId ?? "", ensuredTarget.name.lowercased(), leadOnly ? 1 : 0]
                ) { stmt in
                    (
                        SQLiteDatabase.columnString(stmt, index: 0),
                        SQLiteDatabase.columnInt(stmt, index: 1),
                        SQLiteDatabase.columnString(stmt, index: 2),
                        SQLiteDatabase.columnDouble(stmt, index: 3)
                    )
                }

                if let existingTarget = existingTargets.first {
                    let mergedCount = max(reqCount, existingTarget.1)
                    let mergedNote = existingTarget.2.isEmpty ? noteText : existingTarget.2
                    let earliestCreated = min(srcCreatedAt, existingTarget.3)
                    try db.executeUpdate(
                        sql: """
                        UPDATE story_quotas
                        SET tag_name = ?, required_count = ?, note = ?, created_at = ?, updated_at = ?
                        WHERE id = ?;
                        """,
                        bindings: [ensuredTarget.name, mergedCount, mergedNote, earliestCreated, now, existingTarget.0]
                    )
                    try db.executeUpdate(
                        sql: "DELETE FROM story_quotas WHERE id = ?;",
                        bindings: [srcId]
                    )
                } else {
                    try db.executeUpdate(
                        sql: "UPDATE story_quotas SET tag_name = ?, updated_at = ? WHERE id = ?;",
                        bindings: [ensuredTarget.name, now, srcId]
                    )
                }
            }

            let isSourceCanonical = TagTaxonomy.category(forTagName: sourceClean) != nil
            var removedSourceTag = false
            if !isSourceCanonical {
                try db.executeUpdate(sql: "DELETE FROM tags WHERE name = ? COLLATE NOCASE;", bindings: [sourceClean])
                removedSourceTag = true
            }

            return (affectedIds, removedSourceTag)
        }
    }

    @discardableResult
    public func deleteUnusedCustomTags() throws -> Int {
        try db.transaction {
            let allTags = try db.query(sql: "SELECT name FROM tags;") { stmt in
                SQLiteDatabase.columnString(stmt, index: 0)
            }
            let usedRows = try db.query(sql: """
                SELECT DISTINCT LOWER(tag_name) FROM asset_tags
                UNION
                SELECT DISTINCT LOWER(tag_name) FROM character_tag_quotas
                UNION
                SELECT DISTINCT LOWER(tag_name) FROM story_quotas WHERE tag_name IS NOT NULL AND tag_name != '';
                """) { stmt in
                SQLiteDatabase.columnString(stmt, index: 0)
            }
            let usedSet = Set(usedRows)

            let toDelete = allTags.filter { name in
                TagTaxonomy.category(forTagName: name) == nil && !usedSet.contains(name.lowercased())
            }
            for tagName in toDelete {
                try db.executeUpdate(sql: "DELETE FROM tags WHERE name = ? COLLATE NOCASE;", bindings: [tagName])
            }
            return toDelete.count
        }
    }

    public static func toggleTag(
        _ tagName: String,
        in current: [String],
        tagCategories: [String: String] = [:]
    ) -> [String] {
        let trimmed = tagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return current }

        if current.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return current.filter { $0.caseInsensitiveCompare(trimmed) != .orderedSame }
        }

        var result = current
        let resolvedCategory = TagTaxonomy.category(forTagName: trimmed)?.id
            ?? tagCategories[trimmed.lowercased()]
            ?? "custom"

        if TagTaxonomy.isSingleSelect(categoryId: resolvedCategory) {
            result.removeAll { existing in
                let existingCat = TagTaxonomy.category(forTagName: existing)?.id
                    ?? tagCategories[existing.lowercased()]
                    ?? "custom"
                return existingCat.caseInsensitiveCompare(resolvedCategory) == .orderedSame
            }
        }
        result.append(trimmed)
        return result
    }

    @discardableResult
    public func toggleTagOnAsset(assetId: String, tagName: String, category: String = "custom") throws -> [String] {
        let tag = try ensureTag(name: tagName, category: category)
        let current = try db.query(sql: "SELECT tag_name FROM asset_tags WHERE asset_id = ?;", bindings: [assetId]) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        let allTagCategories = Dictionary(
            try fetchTags().map { ($0.name.lowercased(), $0.category) },
            uniquingKeysWith: { first, _ in first }
        )
        let next = Self.toggleTag(tag.name, in: current, tagCategories: allTagCategories)
        try setAssetTags(assetId: assetId, tags: next)
        return next
    }

    // MARK: - Assets

    private static let assetSelectColumns = """
        id, short_id, filename, file_path, original_filename,
        original_sha256, current_sha256, pixel_hash, dhash,
        width, height, file_size, file_extension,
        character_id, project_id, story_chapter, rating,
        prompt, negative_prompt, model_name, seed, source_tool,
        created_at, updated_at
    """

    public func fetchAssets(projectId: String? = nil) throws -> [VaultAsset] {
        let tagMap = try fetchAllAssetTagsMap()
        let storyMap = try fetchAllAssetStoryChapterMap(projectId: projectId)
        let secondaryCharMap = try fetchAllAssetSecondaryCharactersMap()
        let sql: String
        let bindings: [Any?]
        if let projectId, !projectId.isEmpty {
            sql = "SELECT \(Self.assetSelectColumns) FROM assets WHERE project_id = ? ORDER BY created_at DESC;"
            bindings = [projectId]
        } else {
            sql = "SELECT \(Self.assetSelectColumns) FROM assets ORDER BY created_at DESC;"
            bindings = []
        }
        return try db.query(sql: sql, bindings: bindings) { stmt in
            self.mapAsset(stmt: stmt, tagMap: tagMap, storyMap: storyMap, secondaryCharMap: secondaryCharMap)
        }
    }

    public func insertAsset(_ asset: VaultAsset) throws {
        try db.transaction {
            try db.executeUpdate(
                sql: """
                INSERT INTO assets (
                    id, short_id, filename, file_path, original_filename,
                    original_sha256, current_sha256, pixel_hash, dhash,
                    width, height, file_size, file_extension,
                    character_id, project_id, story_chapter, rating,
                    prompt, negative_prompt, model_name, seed, source_tool,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    asset.id, asset.shortId, asset.filename, asset.filePath, asset.originalFilename,
                    asset.originalSha256, asset.currentSha256, asset.pixelHash, asset.dhash,
                    asset.width, asset.height, asset.fileSize, asset.fileExtension,
                    asset.characterId, asset.projectId, asset.storyChapter, asset.rating,
                    asset.prompt, asset.negativePrompt, asset.modelName, asset.seed, asset.sourceTool,
                    asset.createdAt, asset.updatedAt
                ]
            )
            for tag in asset.tags {
                let canonical = try ensureTag(name: tag).name
                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO asset_tags (asset_id, tag_name) VALUES (?, ?);",
                    bindings: [asset.id, canonical]
                )
            }
            var seenSecondary: Set<String> = []
            for secId in asset.secondaryCharacterIds where !secId.isEmpty && secId != asset.characterId {
                guard !seenSecondary.contains(secId) else { continue }
                seenSecondary.insert(secId)
                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO asset_secondary_characters (asset_id, character_id) VALUES (?, ?);",
                    bindings: [asset.id, secId]
                )
            }
        }
    }

    public func updateAsset(_ asset: VaultAsset) throws {
        try db.executeUpdate(
            sql: """
            UPDATE assets SET
                filename = ?, file_path = ?, current_sha256 = ?,
                character_id = ?, project_id = ?, story_chapter = ?,
                rating = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                asset.filename, asset.filePath, asset.currentSha256,
                asset.characterId, asset.projectId, asset.storyChapter,
                asset.rating, Date().timeIntervalSince1970, asset.id
            ]
        )
    }

    public func updateAssetFileMetrics(
        assetId: String,
        filename: String,
        filePath: String,
        fileExtension: String,
        currentSha256: String,
        pixelHash: String,
        dhash: UInt64,
        width: Int,
        height: Int,
        fileSize: Int64
    ) throws {
        try db.executeUpdate(
            sql: """
            UPDATE assets SET
                filename = ?, file_path = ?, file_extension = ?,
                current_sha256 = ?, pixel_hash = ?, dhash = ?,
                width = ?, height = ?, file_size = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                filename, filePath, fileExtension,
                currentSha256, pixelHash, dhash,
                width, height, fileSize, Date().timeIntervalSince1970, assetId
            ]
        )
    }

    public func updateAssetPrompt(
        assetId: String,
        prompt: String?,
        negativePrompt: String?,
        modelName: String?,
        seed: String?
    ) throws {
        let trimmedPrompt = prompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPrompt = (trimmedPrompt?.isEmpty == false) ? trimmedPrompt : nil
        let cleanNeg = negativePrompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalNeg = (cleanNeg?.isEmpty == false) ? cleanNeg : nil
        let cleanModel = modelName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalModel = (cleanModel?.isEmpty == false) ? cleanModel : nil
        let cleanSeed = seed?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalSeed = (cleanSeed?.isEmpty == false) ? cleanSeed : nil

        try db.executeUpdate(
            sql: """
            UPDATE assets SET
                prompt = ?, negative_prompt = ?, model_name = ?, seed = ?,
                source_tool = CASE WHEN (source_tool IS NULL OR source_tool = '' OR source_tool = 'Manual') AND ? IS NOT NULL THEN 'Manual' ELSE source_tool END,
                updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                cleanPrompt, finalNeg, finalModel, finalSeed,
                cleanPrompt, Date().timeIntervalSince1970, assetId
            ]
        )
    }

    public func setAssetCharacter(assetId: String, characterId: String?) throws {
        try db.transaction {
            try db.executeUpdate(
                sql: "UPDATE assets SET character_id = ?, updated_at = ? WHERE id = ?;",
                bindings: [characterId, Date().timeIntervalSince1970, assetId]
            )
            if let cid = characterId, !cid.isEmpty {
                try db.executeUpdate(
                    sql: "DELETE FROM asset_secondary_characters WHERE asset_id = ? AND character_id = ?;",
                    bindings: [assetId, cid]
                )
            }
        }
    }

    public func setAssetSecondaryCharacters(assetId: String, characterIds: [String]) throws {
        try db.transaction {
            let primaryRows = try db.query(
                sql: "SELECT character_id FROM assets WHERE id = ? LIMIT 1;",
                bindings: [assetId]
            ) { stmt in
                SQLiteDatabase.columnOptionalString(stmt, index: 0)
            }
            let primaryId = primaryRows.first ?? nil

            try db.executeUpdate(sql: "DELETE FROM asset_secondary_characters WHERE asset_id = ?;", bindings: [assetId])
            var seen: Set<String> = []
            for cid in characterIds where !cid.isEmpty && cid != primaryId {
                guard !seen.contains(cid) else { continue }
                seen.insert(cid)
                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO asset_secondary_characters (asset_id, character_id) VALUES (?, ?);",
                    bindings: [assetId, cid]
                )
            }
            try db.executeUpdate(
                sql: "UPDATE assets SET updated_at = ? WHERE id = ?;",
                bindings: [Date().timeIntervalSince1970, assetId]
            )
        }
    }

    public func setAssetTags(assetId: String, tags: [String]) throws {
        try db.transaction {
            try db.executeUpdate(sql: "DELETE FROM asset_tags WHERE asset_id = ?;", bindings: [assetId])
            for tag in tags {
                let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let canonical = try ensureTag(name: trimmed).name
                try db.executeUpdate(
                    sql: "INSERT OR IGNORE INTO asset_tags (asset_id, tag_name) VALUES (?, ?);",
                    bindings: [assetId, canonical]
                )
            }
            try db.executeUpdate(
                sql: "UPDATE assets SET updated_at = ? WHERE id = ?;",
                bindings: [Date().timeIntervalSince1970, assetId]
            )
        }
    }

    public func deleteAssetRecord(id: String) throws {
        try db.transaction {
            try db.executeUpdate(sql: "UPDATE characters SET portrait_asset_id = NULL WHERE portrait_asset_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM assets WHERE id = ?;", bindings: [id])
        }
    }

    public func findExistingAsset(
        embeddedId: String?,
        sha256: String,
        pixelHash: String,
        projectId: String? = nil
    ) throws -> VaultAsset? {
        let tagMap = try fetchAllAssetTagsMap()
        let storyMap = try fetchAllAssetStoryChapterMap(projectId: projectId)
        let secondaryCharMap = try fetchAllAssetSecondaryCharactersMap()
        let scopedPid = (projectId?.isEmpty == false) ? projectId : nil

        if let eid = embeddedId, !eid.isEmpty {
            let sql = scopedPid != nil
                ? "SELECT \(Self.assetSelectColumns) FROM assets WHERE id = ? AND project_id = ? LIMIT 1;"
                : "SELECT \(Self.assetSelectColumns) FROM assets WHERE id = ? LIMIT 1;"
            let bindings: [Any?] = scopedPid != nil ? [eid, scopedPid] : [eid]
            let byId = try db.query(sql: sql, bindings: bindings) { stmt in
                self.mapAsset(stmt: stmt, tagMap: tagMap, storyMap: storyMap, secondaryCharMap: secondaryCharMap)
            }
            if let match = byId.first { return match }
        }

        if !sha256.isEmpty {
            let sql = scopedPid != nil
                ? "SELECT \(Self.assetSelectColumns) FROM assets WHERE (original_sha256 = ? OR current_sha256 = ?) AND project_id = ? LIMIT 1;"
                : "SELECT \(Self.assetSelectColumns) FROM assets WHERE original_sha256 = ? OR current_sha256 = ? LIMIT 1;"
            let bindings: [Any?] = scopedPid != nil ? [sha256, sha256, scopedPid] : [sha256, sha256]
            let bySha = try db.query(sql: sql, bindings: bindings) { stmt in
                self.mapAsset(stmt: stmt, tagMap: tagMap, storyMap: storyMap, secondaryCharMap: secondaryCharMap)
            }
            if let match = bySha.first { return match }
        }

        if !pixelHash.isEmpty && !pixelHash.hasSuffix(":unknown") && !pixelHash.hasSuffix(":unreadable") {
            let sql = scopedPid != nil
                ? "SELECT \(Self.assetSelectColumns) FROM assets WHERE pixel_hash = ? AND project_id = ? LIMIT 1;"
                : "SELECT \(Self.assetSelectColumns) FROM assets WHERE pixel_hash = ? LIMIT 1;"
            let bindings: [Any?] = scopedPid != nil ? [pixelHash, scopedPid] : [pixelHash]
            let byPixel = try db.query(sql: sql, bindings: bindings) { stmt in
                self.mapAsset(stmt: stmt, tagMap: tagMap, storyMap: storyMap, secondaryCharMap: secondaryCharMap)
            }
            if let match = byPixel.first { return match }
        }

        return nil
    }

    // MARK: - Story Chapters, Beats & Placements

    public func fetchChapters(projectId: String) throws -> [StoryChapter] {
        try db.query(
            sql: """
            SELECT id, project_id, title, sort_order, color_hex, purpose, target_pages, dialogue_ideas, affinity_file_path, chapter_pdf_path, is_lettering_complete, lettered_pages_override, created_at
            FROM story_chapters
            WHERE project_id = ?
            ORDER BY sort_order ASC, created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            StoryChapter(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                title: SQLiteDatabase.columnString(stmt, index: 2),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 3),
                colorHex: SQLiteDatabase.columnString(stmt, index: 4),
                purpose: SQLiteDatabase.columnString(stmt, index: 5),
                targetPages: SQLiteDatabase.columnInt(stmt, index: 6),
                dialogueIdeas: SQLiteDatabase.columnString(stmt, index: 7),
                affinityFilePath: SQLiteDatabase.columnOptionalString(stmt, index: 8),
                chapterPdfPath: SQLiteDatabase.columnOptionalString(stmt, index: 9),
                isLetteringComplete: SQLiteDatabase.columnBool(stmt, index: 10),
                letteredPagesOverride: SQLiteDatabase.columnOptionalInt(stmt, index: 11),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 12)
            )
        }
    }

    public func fetchBeats(projectId: String) throws -> [StoryBeat] {
        try db.query(
            sql: """
            SELECT sb.id, sb.chapter_id, sb.title, sb.description, sb.sort_order, sb.target_pages, sb.is_required, sb.created_at
            FROM story_beats sb
            JOIN story_chapters sc ON sb.chapter_id = sc.id
            WHERE sc.project_id = ?
            ORDER BY sc.sort_order ASC, sb.sort_order ASC, sb.created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            StoryBeat(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                chapterId: SQLiteDatabase.columnString(stmt, index: 1),
                title: SQLiteDatabase.columnString(stmt, index: 2),
                description: SQLiteDatabase.columnString(stmt, index: 3),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 4),
                targetPages: SQLiteDatabase.columnInt(stmt, index: 5),
                isRequired: SQLiteDatabase.columnBool(stmt, index: 6),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    public func fetchPlacements(projectId: String) throws -> [StoryPlacement] {
        try db.query(
            sql: """
            SELECT sp.id, sp.beat_id, sp.asset_id, sp.sort_order, sp.notes, sp.is_speech_bubble_done, sp.created_at
            FROM story_placements sp
            JOIN story_beats sb ON sp.beat_id = sb.id
            JOIN story_chapters sc ON sb.chapter_id = sc.id
            WHERE sc.project_id = ?
            ORDER BY sb.sort_order ASC, sp.sort_order ASC, sp.created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            StoryPlacement(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                beatId: SQLiteDatabase.columnString(stmt, index: 1),
                assetId: SQLiteDatabase.columnString(stmt, index: 2),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 3),
                notes: SQLiteDatabase.columnString(stmt, index: 4),
                isSpeechBubbleDone: SQLiteDatabase.columnBool(stmt, index: 5),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 6)
            )
        }
    }

    @discardableResult
    public func applyStoryTemplate(
        _ doc: StoryTemplateDocument,
        toProjectId projectId: String,
        append: Bool = false,
        resolvedCharacterMap: [String: String] = [:],
        resolvedTagMap: [String: String] = [:]
    ) throws -> [String] {
        let now = Date().timeIntervalSince1970
        let totalRecommended = doc.template.recommendedPageCount ?? 60
        let sortedSections = doc.sections.sorted { $0.order < $1.order }
        let requiredChars = doc.requiredCharacters ?? []

        // Build case-insensitive character mapping lookup
        var lowerCharMap: [String: String] = [:]
        for (k, v) in resolvedCharacterMap {
            lowerCharMap[k.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = v
        }
        var lowerTagMap: [String: String] = [:]
        for (k, v) in resolvedTagMap {
            lowerTagMap[k.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = v
        }

        func resolveCharacterId(forRule rule: StoryTemplateQuotaRule) throws -> String? {
            guard let rawChar = rule.character?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawChar.isEmpty else {
                return nil
            }
            if let direct = lowerCharMap[rawChar.lowercased()] {
                return direct
            }
            if let slotKey = StoryTemplateValidationEngine.resolveCharacterSlotKey(
                forReference: rawChar,
                in: requiredChars
            ), let resolved = lowerCharMap[slotKey.lowercased()] {
                return resolved
            }
            throw SQLiteDatabase.DatabaseError.executionFailed(
                "Unresolved template character reference '\(rawChar)' while applying '\(doc.template.name)'."
            )
        }

        func resolveTagName(forRule rule: StoryTemplateQuotaRule) -> String? {
            guard let rawTag = rule.tag?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawTag.isEmpty else {
                return nil
            }
            if let mapped = lowerTagMap[rawTag.lowercased()] {
                return mapped
            }
            return TagTaxonomy.category(forTagName: rawTag)?
                .tags.first(where: { $0.caseInsensitiveCompare(rawTag) == .orderedSame })
                ?? rawTag
        }

        return try db.transaction {
            for (ctIdx, customTag) in (doc.customTags ?? []).enumerated() {
                let cleanTag = customTag.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleanTag.isEmpty else { continue }
                let existingTag = try db.query(
                    sql: "SELECT 1 FROM tags WHERE name = ? COLLATE NOCASE LIMIT 1;",
                    bindings: [cleanTag]
                ) { _ in 1 }
                if existingTag.isEmpty {
                    let resolvedCategory = TagTaxonomy.category(forTagName: cleanTag)?.id
                        ?? TagTaxonomy.category(forCategoryId: customTag.category)?.id
                        ?? "custom"
                    try db.executeUpdate(
                        sql: "INSERT INTO tags (id, name, category, is_pinned, created_at) VALUES (?, ?, ?, 0, ?);",
                        bindings: [UUID().uuidString, cleanTag, resolvedCategory, now + Double(ctIdx) * 0.0001]
                    )
                }
            }

            let baseSortOrder: Int
            if append {
                let maxRows = try db.query(
                    sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_chapters WHERE project_id = ?;",
                    bindings: [projectId]
                ) { SQLiteDatabase.columnInt($0, index: 0) }
                baseSortOrder = (maxRows.first ?? -1) + 1
            } else {
                try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE project_id = ?;", bindings: [projectId])
                try db.executeUpdate(sql: "DELETE FROM story_chapters WHERE project_id = ?;", bindings: [projectId])
                baseSortOrder = 0
            }

            var insertedChapterIds: [String] = []
            for (secIdx, section) in sortedSections.enumerated() {
                let chapterId = UUID().uuidString
                insertedChapterIds.append(chapterId)
                let targetPages = section.allocation.resolvedTargetPages(totalRecommended: totalRecommended)
                let dialogueText = (section.dialogueIdeas ?? []).joined(separator: "\n")

                try db.executeUpdate(
                    sql: """
                    INSERT INTO story_chapters (
                        id, project_id, title, sort_order, color_hex, purpose, target_pages, dialogue_ideas, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """,
                    bindings: [
                        chapterId, projectId, section.name, baseSortOrder + secIdx,
                        section.color, section.purpose, targetPages, dialogueText, now + Double(secIdx) * 0.001
                    ]
                )

                let nestedBeats = section.beats ?? []
                if nestedBeats.isEmpty {
                    try db.executeUpdate(
                        sql: """
                        INSERT INTO story_beats (
                            id, chapter_id, title, description, sort_order, target_pages, is_required, created_at
                        ) VALUES (?, ?, ?, ?, 0, ?, 1, ?);
                        """,
                        bindings: [UUID().uuidString, chapterId, section.name, section.purpose, targetPages, now]
                    )
                } else {
                    let perBeatPages = max(1, targetPages / max(1, nestedBeats.count))
                    for (beatIdx, beat) in nestedBeats.enumerated() {
                        try db.executeUpdate(
                            sql: """
                            INSERT INTO story_beats (
                                id, chapter_id, title, description, sort_order, target_pages, is_required, created_at
                            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                            """,
                            bindings: [
                                UUID().uuidString, chapterId, beat.name, beat.description,
                                beatIdx, perBeatPages, (beat.required ?? true) ? 1 : 0,
                                now + Double(beatIdx) * 0.0001
                            ]
                        )
                    }
                }

                for rule in section.quotas ?? [] where rule.requiredCount > 0 {
                    let charId = try resolveCharacterId(forRule: rule)
                    let tagName = resolveTagName(forRule: rule)
                    _ = try upsertStoryQuotaLocked(
                        projectId: projectId,
                        chapterId: chapterId,
                        characterId: charId,
                        tagName: tagName,
                        requiredCount: rule.requiredCount,
                        leadOnly: rule.leadOnly ?? false,
                        note: rule.note ?? "",
                        addToExisting: true,
                        now: now
                    )
                }
            }

            for rule in doc.storyQuotas ?? [] where rule.requiredCount > 0 {
                let charId = try resolveCharacterId(forRule: rule)
                let tagName = resolveTagName(forRule: rule)
                _ = try upsertStoryQuotaLocked(
                    projectId: projectId,
                    chapterId: nil,
                    characterId: charId,
                    tagName: tagName,
                    requiredCount: rule.requiredCount,
                    leadOnly: rule.leadOnly ?? false,
                    note: rule.note ?? "",
                    addToExisting: true,
                    now: now
                )
            }

            return insertedChapterIds
        }
    }

    @discardableResult
    public func createChapter(
        projectId: String,
        title: String,
        colorHex: String = "#A52338",
        purpose: String = "",
        targetPages: Int = 10,
        includeStarterBeat: Bool = true
    ) throws -> StoryChapter {
        let maxRows = try db.query(
            sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_chapters WHERE project_id = ?;",
            bindings: [projectId]
        ) { SQLiteDatabase.columnInt($0, index: 0) }
        let order = (maxRows.first ?? -1) + 1
        let chapter = StoryChapter(
            projectId: projectId,
            title: title,
            sortOrder: order,
            colorHex: colorHex,
            purpose: purpose,
            targetPages: targetPages
        )
        try db.transaction {
            try db.executeUpdate(
                sql: """
                INSERT INTO story_chapters (
                    id, project_id, title, sort_order, color_hex, purpose, target_pages, dialogue_ideas, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, '', ?);
                """,
                bindings: [chapter.id, chapter.projectId, chapter.title, chapter.sortOrder, chapter.colorHex, chapter.purpose, chapter.targetPages, chapter.createdAt]
            )
            if includeStarterBeat {
                // Automatically add 1 starter Beat so the new chapter is immediately placeable
                try db.executeUpdate(
                    sql: """
                    INSERT INTO story_beats (
                        id, chapter_id, title, description, sort_order, target_pages, is_required, created_at
                    ) VALUES (?, ?, ?, '', 0, ?, 1, ?);
                    """,
                    bindings: [UUID().uuidString, chapter.id, "Beat 1", max(1, targetPages), chapter.createdAt]
                )
            }
        }
        return chapter
    }

    public func updateChapter(_ chapter: StoryChapter) throws {
        try db.executeUpdate(
            sql: """
            UPDATE story_chapters
            SET title = ?, color_hex = ?, purpose = ?, target_pages = ?, dialogue_ideas = ?
            WHERE id = ?;
            """,
            bindings: [
                chapter.title,
                chapter.colorHex,
                chapter.purpose,
                max(1, chapter.targetPages),
                chapter.dialogueIdeas,
                chapter.id
            ]
        )
    }

    public func reorderChapters(projectId: String, orderedIds: [String]) throws {
        try db.transaction {
            for (idx, chapterId) in orderedIds.enumerated() {
                try db.executeUpdate(
                    sql: "UPDATE story_chapters SET sort_order = ? WHERE id = ? AND project_id = ?;",
                    bindings: [idx, chapterId, projectId]
                )
            }
        }
    }

    public func deleteChapter(id: String) throws {
        try db.transaction {
            try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE chapter_id = ?;", bindings: [id])
            try db.executeUpdate(sql: "DELETE FROM story_chapters WHERE id = ?;", bindings: [id])
        }
    }

    // MARK: - Story Quotas

    public func fetchStoryQuotas(projectId: String) throws -> [StoryQuota] {
        try db.query(
            sql: """
            SELECT id, project_id, chapter_id, character_id, tag_name, required_count, lead_only, note, created_at, updated_at
            FROM story_quotas
            WHERE project_id = ?
            ORDER BY CASE WHEN chapter_id IS NULL THEN 0 ELSE 1 END ASC, created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            StoryQuota(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                chapterId: SQLiteDatabase.columnOptionalString(stmt, index: 2),
                characterId: SQLiteDatabase.columnOptionalString(stmt, index: 3),
                tagName: SQLiteDatabase.columnOptionalString(stmt, index: 4),
                requiredCount: SQLiteDatabase.columnInt(stmt, index: 5),
                leadOnly: SQLiteDatabase.columnInt(stmt, index: 6) != 0,
                note: SQLiteDatabase.columnString(stmt, index: 7),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 8),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 9)
            )
        }
    }

    @discardableResult
    public func upsertStoryQuota(
        projectId: String,
        chapterId: String? = nil,
        characterId: String? = nil,
        tagName: String? = nil,
        requiredCount: Int,
        leadOnly: Bool = false,
        note: String = "",
        addToExisting: Bool = false
    ) throws -> StoryQuota? {
        try db.transaction {
            try upsertStoryQuotaLocked(
                projectId: projectId,
                chapterId: chapterId,
                characterId: characterId,
                tagName: tagName,
                requiredCount: requiredCount,
                leadOnly: leadOnly,
                note: note,
                addToExisting: addToExisting,
                now: Date().timeIntervalSince1970
            )
        }
    }

    @discardableResult
    private func upsertStoryQuotaLocked(
        projectId: String,
        chapterId: String?,
        characterId: String?,
        tagName: String?,
        requiredCount: Int,
        leadOnly: Bool,
        note: String,
        addToExisting: Bool,
        now: Double
    ) throws -> StoryQuota? {
        let cleanChapterId = (chapterId?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? chapterId?.trimmingCharacters(in: .whitespacesAndNewlines)
            : nil
        let cleanCharId = (characterId?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? characterId?.trimmingCharacters(in: .whitespacesAndNewlines)
            : nil
        let rawTag = tagName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let canonicalTag: String? = if let rawTag, !rawTag.isEmpty {
            TagTaxonomy.category(forTagName: rawTag)?
                .tags.first(where: { $0.caseInsensitiveCompare(rawTag) == .orderedSame })
                ?? rawTag
        } else {
            nil
        }

        guard cleanCharId != nil || canonicalTag != nil else { return nil }
        let effectiveLeadOnly = cleanCharId != nil ? leadOnly : false
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        let existingRows = try db.query(
            sql: """
            SELECT id, required_count, note, created_at
            FROM story_quotas
            WHERE project_id = ?
              AND COALESCE(chapter_id, '') = ?
              AND COALESCE(character_id, '') = ?
              AND COALESCE(LOWER(tag_name), '') = ?
              AND lead_only = ?
            LIMIT 1;
            """,
            bindings: [
                projectId,
                cleanChapterId ?? "",
                cleanCharId ?? "",
                (canonicalTag ?? "").lowercased(),
                effectiveLeadOnly ? 1 : 0
            ]
        ) { stmt in
            (
                SQLiteDatabase.columnString(stmt, index: 0),
                SQLiteDatabase.columnInt(stmt, index: 1),
                SQLiteDatabase.columnString(stmt, index: 2),
                SQLiteDatabase.columnDouble(stmt, index: 3)
            )
        }

        if requiredCount <= 0 {
            try db.executeUpdate(
                sql: """
                DELETE FROM story_quotas
                WHERE project_id = ?
                  AND COALESCE(chapter_id, '') = ?
                  AND COALESCE(character_id, '') = ?
                  AND COALESCE(LOWER(tag_name), '') = ?
                  AND lead_only = ?;
                """,
                bindings: [
                    projectId,
                    cleanChapterId ?? "",
                    cleanCharId ?? "",
                    (canonicalTag ?? "").lowercased(),
                    effectiveLeadOnly ? 1 : 0
                ]
            )
            return nil
        }

        if let existing = existingRows.first {
            let newCount = addToExisting ? (existing.1 + requiredCount) : requiredCount
            let mergedNote = cleanNote.isEmpty ? existing.2 : cleanNote
            try db.executeUpdate(
                sql: """
                UPDATE story_quotas
                SET tag_name = ?, required_count = ?, note = ?, updated_at = ?
                WHERE id = ?;
                """,
                bindings: [canonicalTag, newCount, mergedNote, now, existing.0]
            )
            return StoryQuota(
                id: existing.0,
                projectId: projectId,
                chapterId: cleanChapterId,
                characterId: cleanCharId,
                tagName: canonicalTag,
                requiredCount: newCount,
                leadOnly: effectiveLeadOnly,
                note: mergedNote,
                createdAt: existing.3,
                updatedAt: now
            )
        } else {
            let quota = StoryQuota(
                projectId: projectId,
                chapterId: cleanChapterId,
                characterId: cleanCharId,
                tagName: canonicalTag,
                requiredCount: requiredCount,
                leadOnly: effectiveLeadOnly,
                note: cleanNote,
                createdAt: now,
                updatedAt: now
            )
            try db.executeUpdate(
                sql: """
                INSERT INTO story_quotas (
                    id, project_id, chapter_id, character_id, tag_name, required_count, lead_only, note, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    quota.id, quota.projectId, quota.chapterId, quota.characterId,
                    quota.tagName, quota.requiredCount, quota.leadOnly ? 1 : 0,
                    quota.note, quota.createdAt, quota.updatedAt
                ]
            )
            return quota
        }
    }

    public func updateStoryQuota(
        id: String,
        requiredCount: Int,
        leadOnly: Bool? = nil,
        note: String? = nil
    ) throws {
        let now = Date().timeIntervalSince1970
        try db.transaction {
            let rows = try db.query(
                sql: """
                SELECT project_id, chapter_id, character_id, tag_name, required_count, lead_only, note
                FROM story_quotas
                WHERE id = ?
                LIMIT 1;
                """,
                bindings: [id]
            ) { stmt in
                (
                    SQLiteDatabase.columnString(stmt, index: 0),
                    SQLiteDatabase.columnOptionalString(stmt, index: 1),
                    SQLiteDatabase.columnOptionalString(stmt, index: 2),
                    SQLiteDatabase.columnOptionalString(stmt, index: 3),
                    SQLiteDatabase.columnInt(stmt, index: 4),
                    SQLiteDatabase.columnInt(stmt, index: 5) != 0,
                    SQLiteDatabase.columnString(stmt, index: 6)
                )
            }
            guard let row = rows.first else { return }

            if requiredCount <= 0 {
                try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE id = ?;", bindings: [id])
                return
            }

            let resolvedLeadOnly = (row.2 != nil) ? (leadOnly ?? row.5) : false
            let resolvedNote = (note ?? row.6).trimmingCharacters(in: .whitespacesAndNewlines)

            let collisions = try db.query(
                sql: """
                SELECT id, required_count, note
                FROM story_quotas
                WHERE id != ?
                  AND project_id = ?
                  AND COALESCE(chapter_id, '') = ?
                  AND COALESCE(character_id, '') = ?
                  AND COALESCE(LOWER(tag_name), '') = ?
                  AND lead_only = ?
                LIMIT 1;
                """,
                bindings: [
                    id,
                    row.0,
                    row.1 ?? "",
                    row.2 ?? "",
                    (row.3 ?? "").lowercased(),
                    resolvedLeadOnly ? 1 : 0
                ]
            ) { stmt in
                (
                    SQLiteDatabase.columnString(stmt, index: 0),
                    SQLiteDatabase.columnInt(stmt, index: 1),
                    SQLiteDatabase.columnString(stmt, index: 2)
                )
            }

            if let collision = collisions.first {
                let mergedCount = max(requiredCount, collision.1)
                let mergedNote = resolvedNote.isEmpty ? collision.2 : resolvedNote
                try db.executeUpdate(
                    sql: "UPDATE story_quotas SET required_count = ?, note = ?, updated_at = ? WHERE id = ?;",
                    bindings: [mergedCount, mergedNote, now, collision.0]
                )
                try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE id = ?;", bindings: [id])
            } else {
                try db.executeUpdate(
                    sql: "UPDATE story_quotas SET required_count = ?, lead_only = ?, note = ?, updated_at = ? WHERE id = ?;",
                    bindings: [requiredCount, resolvedLeadOnly ? 1 : 0, resolvedNote, now, id]
                )
            }
        }
    }

    public func deleteStoryQuota(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE id = ?;", bindings: [id])
    }

    public func clearStoryQuotas(projectId: String) throws {
        try db.executeUpdate(sql: "DELETE FROM story_quotas WHERE project_id = ?;", bindings: [projectId])
    }

    public func setChapterAffinityFile(chapterId: String, filePath: String?) throws {
        try db.executeUpdate(
            sql: "UPDATE story_chapters SET affinity_file_path = ? WHERE id = ?;",
            bindings: [filePath, chapterId]
        )
    }

    public func setChapterPdfFile(chapterId: String, filePath: String?) throws {
        try db.executeUpdate(
            sql: "UPDATE story_chapters SET chapter_pdf_path = ? WHERE id = ?;",
            bindings: [filePath, chapterId]
        )
    }

    public func setChapterLetteringProgress(chapterId: String, isComplete: Bool, letteredPagesOverride: Int?) throws {
        let clampedOverride = letteredPagesOverride.map { max(0, $0) }
        try db.executeUpdate(
            sql: "UPDATE story_chapters SET is_lettering_complete = ?, lettered_pages_override = ? WHERE id = ?;",
            bindings: [isComplete ? 1 : 0, clampedOverride, chapterId]
        )
    }

    // MARK: - Project Publish Plan & Export History

    public func fetchProjectPublishPlan(projectId: String) throws -> ProjectPublishPlan {
        let rows = try db.query(
            sql: """
            SELECT
                project_id, planned_publish_at, target_pages_override, planned_off_days,
                missing_art_rate_override, unfinished_art_rate_override, speech_bubbles_rate_override,
                cover_proof_days_override, print_upload_days_override, contingency_pct_override,
                working_weekdays_mask_override, is_cover_proof_done, is_print_buffer_done,
                is_copyright_verified, is_proof_ordered, is_proof_approved,
                trim_preset_id, trim_width_mm, trim_height_mm, bleed_mm, safe_margin_mm,
                paper_stock_preset_id, paper_caliper_mm_per_page, cover_thickness_mm, page_count_source,
                front_cover_path, back_cover_path, full_wrap_cover_path,
                isbn13, edition, author_name, publisher_name, list_price, updated_at
            FROM project_publish_plans
            WHERE project_id = ?
            LIMIT 1;
            """,
            bindings: [projectId]
        ) { stmt in
            let sourceRaw = SQLiteDatabase.columnString(stmt, index: 24)
            return ProjectPublishPlan(
                projectId: SQLiteDatabase.columnString(stmt, index: 0),
                plannedPublishAt: SQLiteDatabase.columnOptionalDouble(stmt, index: 1),
                targetPagesOverride: SQLiteDatabase.columnOptionalInt(stmt, index: 2),
                plannedOffDays: SQLiteDatabase.columnInt(stmt, index: 3),
                missingArtPagesPerDayOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 4),
                unfinishedArtPagesPerDayOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 5),
                speechBubblesPagesPerDayOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 6),
                coverAndProofreadingDaysOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 7),
                printUploadBufferDaysOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 8),
                contingencyPercentOverride: SQLiteDatabase.columnOptionalDouble(stmt, index: 9),
                workingWeekdaysMaskOverride: SQLiteDatabase.columnOptionalInt(stmt, index: 10),
                isCoverAndProofreadingDone: SQLiteDatabase.columnBool(stmt, index: 11),
                isPrintUploadBufferDone: SQLiteDatabase.columnBool(stmt, index: 12),
                isCopyrightVerified: SQLiteDatabase.columnBool(stmt, index: 13),
                isProofOrdered: SQLiteDatabase.columnBool(stmt, index: 14),
                isProofApproved: SQLiteDatabase.columnBool(stmt, index: 15),
                trimPresetId: SQLiteDatabase.columnString(stmt, index: 16),
                trimWidthMm: SQLiteDatabase.columnDouble(stmt, index: 17),
                trimHeightMm: SQLiteDatabase.columnDouble(stmt, index: 18),
                bleedMm: SQLiteDatabase.columnDouble(stmt, index: 19),
                safeMarginMm: SQLiteDatabase.columnDouble(stmt, index: 20),
                paperStockPresetId: SQLiteDatabase.columnString(stmt, index: 21),
                paperCaliperMmPerPage: SQLiteDatabase.columnDouble(stmt, index: 22),
                coverThicknessMm: SQLiteDatabase.columnDouble(stmt, index: 23),
                pageCountSource: PrintPageCountSource(rawValue: sourceRaw) ?? .targetPages,
                frontCoverPath: SQLiteDatabase.columnOptionalString(stmt, index: 25),
                backCoverPath: SQLiteDatabase.columnOptionalString(stmt, index: 26),
                fullWrapCoverPath: SQLiteDatabase.columnOptionalString(stmt, index: 27),
                isbn13: SQLiteDatabase.columnString(stmt, index: 28),
                edition: SQLiteDatabase.columnString(stmt, index: 29),
                authorName: SQLiteDatabase.columnString(stmt, index: 30),
                publisherName: SQLiteDatabase.columnString(stmt, index: 31),
                listPrice: SQLiteDatabase.columnString(stmt, index: 32),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 33)
            )
        }
        return rows.first ?? ProjectPublishPlan.defaultPlan(for: projectId)
    }

    public func upsertProjectPublishPlan(_ plan: ProjectPublishPlan) throws {
        try db.executeUpdate(
            sql: """
            INSERT INTO project_publish_plans (
                project_id, planned_publish_at, target_pages_override, planned_off_days,
                missing_art_rate_override, unfinished_art_rate_override, speech_bubbles_rate_override,
                cover_proof_days_override, print_upload_days_override, contingency_pct_override,
                working_weekdays_mask_override, is_cover_proof_done, is_print_buffer_done,
                is_copyright_verified, is_proof_ordered, is_proof_approved,
                trim_preset_id, trim_width_mm, trim_height_mm, bleed_mm, safe_margin_mm,
                paper_stock_preset_id, paper_caliper_mm_per_page, cover_thickness_mm, page_count_source,
                front_cover_path, back_cover_path, full_wrap_cover_path,
                isbn13, edition, author_name, publisher_name, list_price, updated_at
            ) VALUES (
                ?, ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?, ?, ?,
                ?, ?, ?, ?,
                ?, ?, ?,
                ?, ?, ?, ?, ?, ?
            )
            ON CONFLICT(project_id) DO UPDATE SET
                planned_publish_at = excluded.planned_publish_at,
                target_pages_override = excluded.target_pages_override,
                planned_off_days = excluded.planned_off_days,
                missing_art_rate_override = excluded.missing_art_rate_override,
                unfinished_art_rate_override = excluded.unfinished_art_rate_override,
                speech_bubbles_rate_override = excluded.speech_bubbles_rate_override,
                cover_proof_days_override = excluded.cover_proof_days_override,
                print_upload_days_override = excluded.print_upload_days_override,
                contingency_pct_override = excluded.contingency_pct_override,
                working_weekdays_mask_override = excluded.working_weekdays_mask_override,
                is_cover_proof_done = excluded.is_cover_proof_done,
                is_print_buffer_done = excluded.is_print_buffer_done,
                is_copyright_verified = excluded.is_copyright_verified,
                is_proof_ordered = excluded.is_proof_ordered,
                is_proof_approved = excluded.is_proof_approved,
                trim_preset_id = excluded.trim_preset_id,
                trim_width_mm = excluded.trim_width_mm,
                trim_height_mm = excluded.trim_height_mm,
                bleed_mm = excluded.bleed_mm,
                safe_margin_mm = excluded.safe_margin_mm,
                paper_stock_preset_id = excluded.paper_stock_preset_id,
                paper_caliper_mm_per_page = excluded.paper_caliper_mm_per_page,
                cover_thickness_mm = excluded.cover_thickness_mm,
                page_count_source = excluded.page_count_source,
                front_cover_path = excluded.front_cover_path,
                back_cover_path = excluded.back_cover_path,
                full_wrap_cover_path = excluded.full_wrap_cover_path,
                isbn13 = excluded.isbn13,
                edition = excluded.edition,
                author_name = excluded.author_name,
                publisher_name = excluded.publisher_name,
                list_price = excluded.list_price,
                updated_at = excluded.updated_at;
            """,
            bindings: [
                plan.projectId,
                plan.plannedPublishAt,
                plan.targetPagesOverride,
                max(0, plan.plannedOffDays),
                plan.missingArtPagesPerDayOverride,
                plan.unfinishedArtPagesPerDayOverride,
                plan.speechBubblesPagesPerDayOverride,
                plan.coverAndProofreadingDaysOverride,
                plan.printUploadBufferDaysOverride,
                plan.contingencyPercentOverride,
                plan.workingWeekdaysMaskOverride,
                plan.isCoverAndProofreadingDone ? 1 : 0,
                plan.isPrintUploadBufferDone ? 1 : 0,
                plan.isCopyrightVerified ? 1 : 0,
                plan.isProofOrdered ? 1 : 0,
                plan.isProofApproved ? 1 : 0,
                plan.trimPresetId,
                plan.trimWidthMm,
                plan.trimHeightMm,
                plan.bleedMm,
                plan.safeMarginMm,
                plan.paperStockPresetId,
                plan.paperCaliperMmPerPage,
                plan.coverThicknessMm,
                plan.pageCountSource.rawValue,
                plan.frontCoverPath,
                plan.backCoverPath,
                plan.fullWrapCoverPath,
                plan.isbn13,
                plan.edition,
                plan.authorName,
                plan.publisherName,
                plan.listPrice,
                plan.updatedAt
            ]
        )
    }

    public func fetchPublishExportHistory(projectId: String, limit: Int = 50) throws -> [PublishExportRecord] {
        try db.query(
            sql: """
            SELECT id, project_id, output_path, filename, merged_chapter_count, total_page_count, file_size, icc_profile_name, engine_used, exported_at
            FROM publish_export_history
            WHERE project_id = ?
            ORDER BY exported_at DESC
            LIMIT ?;
            """,
            bindings: [projectId, max(1, limit)]
        ) { stmt in
            PublishExportRecord(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                outputPath: SQLiteDatabase.columnString(stmt, index: 2),
                filename: SQLiteDatabase.columnString(stmt, index: 3),
                mergedChapterCount: SQLiteDatabase.columnInt(stmt, index: 4),
                totalPageCount: SQLiteDatabase.columnInt(stmt, index: 5),
                fileSize: SQLiteDatabase.columnInt64(stmt, index: 6),
                iccProfileName: SQLiteDatabase.columnString(stmt, index: 7),
                engineUsed: SQLiteDatabase.columnString(stmt, index: 8),
                exportedAt: SQLiteDatabase.columnDouble(stmt, index: 9)
            )
        }
    }

    public func insertPublishExportRecord(_ record: PublishExportRecord) throws {
        try db.executeUpdate(
            sql: """
            INSERT INTO publish_export_history (
                id, project_id, output_path, filename, merged_chapter_count, total_page_count, file_size, icc_profile_name, engine_used, exported_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                record.id,
                record.projectId,
                record.outputPath,
                record.filename,
                record.mergedChapterCount,
                record.totalPageCount,
                record.fileSize,
                record.iccProfileName,
                record.engineUsed,
                record.exportedAt
            ]
        )
    }

    public func deletePublishExportRecord(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM publish_export_history WHERE id = ?;", bindings: [id])
    }

    // MARK: - Daily Production Activity Log

    public func logProductionActivity(
        projectId: String,
        type: ProductionActivityType,
        delta: Int,
        dayKey: String,
        assetId: String? = nil,
        chapterId: String? = nil,
        timestamp: Double = Date().timeIntervalSince1970
    ) throws {
        guard delta != 0 else { return }
        try db.executeUpdate(
            sql: """
            INSERT INTO production_activity_log (
                id, project_id, activity_type, day_key, delta, asset_id, chapter_id, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                UUID().uuidString,
                projectId,
                type.rawValue,
                dayKey,
                delta,
                assetId,
                chapterId,
                timestamp
            ]
        )
    }

    public func fetchProductionActivityLogs(
        projectId: String,
        sinceDayKey: String? = nil
    ) throws -> [ProductionActivityEntry] {
        let sql: String
        let bindings: [Any?]
        if let sinceDayKey, !sinceDayKey.isEmpty {
            sql = """
            SELECT id, project_id, activity_type, day_key, delta, asset_id, chapter_id, created_at
            FROM production_activity_log
            WHERE project_id = ? AND day_key >= ?
            ORDER BY created_at ASC;
            """
            bindings = [projectId, sinceDayKey]
        } else {
            sql = """
            SELECT id, project_id, activity_type, day_key, delta, asset_id, chapter_id, created_at
            FROM production_activity_log
            WHERE project_id = ?
            ORDER BY created_at ASC;
            """
            bindings = [projectId]
        }

        return try db.query(sql: sql, bindings: bindings) { stmt in
            let typeRaw = SQLiteDatabase.columnString(stmt, index: 2)
            return ProductionActivityEntry(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                activityType: ProductionActivityType(rawValue: typeRaw) ?? .artReady,
                dayKey: SQLiteDatabase.columnString(stmt, index: 3),
                delta: SQLiteDatabase.columnInt(stmt, index: 4),
                assetId: SQLiteDatabase.columnOptionalString(stmt, index: 5),
                chapterId: SQLiteDatabase.columnOptionalString(stmt, index: 6),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    @discardableResult
    public func createBeat(chapterId: String, title: String, description: String = "", targetPages: Int = 4) throws -> StoryBeat {
        let maxRows = try db.query(
            sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_beats WHERE chapter_id = ?;",
            bindings: [chapterId]
        ) { SQLiteDatabase.columnInt($0, index: 0) }
        let order = (maxRows.first ?? -1) + 1
        let beat = StoryBeat(
            chapterId: chapterId,
            title: title,
            description: description,
            sortOrder: order,
            targetPages: targetPages
        )
        try db.executeUpdate(
            sql: """
            INSERT INTO story_beats (
                id, chapter_id, title, description, sort_order, target_pages, is_required, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [beat.id, beat.chapterId, beat.title, beat.description, beat.sortOrder, beat.targetPages, beat.isRequired ? 1 : 0, beat.createdAt]
        )
        return beat
    }

    public func updateBeat(_ beat: StoryBeat) throws {
        try db.executeUpdate(
            sql: "UPDATE story_beats SET title = ?, description = ?, target_pages = ? WHERE id = ?;",
            bindings: [beat.title, beat.description, beat.targetPages, beat.id]
        )
    }

    public func deleteBeat(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM story_beats WHERE id = ?;", bindings: [id])
    }

    public func reorderBeats(chapterId: String, orderedIds: [String]) throws {
        try db.transaction {
            for (idx, beatId) in orderedIds.enumerated() {
                try db.executeUpdate(
                    sql: "UPDATE story_beats SET sort_order = ? WHERE id = ? AND chapter_id = ?;",
                    bindings: [idx, beatId, chapterId]
                )
            }
        }
    }

    public func moveBeat(beatId: String, toChapterId targetChapterId: String) throws {
        try db.transaction {
            let sourceRows = try db.query(
                sql: "SELECT chapter_id FROM story_beats WHERE id = ?;",
                bindings: [beatId]
            ) { SQLiteDatabase.columnString($0, index: 0) }
            guard let sourceChapterId = sourceRows.first else {
                throw SQLiteDatabase.DatabaseError.executionFailed("Beat '\(beatId)' not found.")
            }
            if sourceChapterId == targetChapterId { return }

            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_beats WHERE chapter_id = ?;",
                bindings: [targetChapterId]
            ) { SQLiteDatabase.columnInt($0, index: 0) }
            let nextOrder = (maxRows.first ?? -1) + 1

            try db.executeUpdate(
                sql: "UPDATE story_beats SET chapter_id = ?, sort_order = ? WHERE id = ?;",
                bindings: [targetChapterId, nextOrder, beatId]
            )

            let remainingIds = try db.query(
                sql: "SELECT id FROM story_beats WHERE chapter_id = ? ORDER BY sort_order ASC, created_at ASC;",
                bindings: [sourceChapterId]
            ) { SQLiteDatabase.columnString($0, index: 0) }
            for (idx, id) in remainingIds.enumerated() {
                try db.executeUpdate(
                    sql: "UPDATE story_beats SET sort_order = ? WHERE id = ?;",
                    bindings: [idx, id]
                )
            }
        }
    }

    // MARK: - Story Scratchpad Ideas

    public func fetchScratchpadIdeas(projectId: String) throws -> [StoryScratchpadIdea] {
        try db.query(
            sql: """
            SELECT id, project_id, title, notes, estimated_pages, sort_order, created_at, updated_at
            FROM story_scratchpad_ideas
            WHERE project_id = ?
            ORDER BY sort_order ASC, created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            StoryScratchpadIdea(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                title: SQLiteDatabase.columnString(stmt, index: 2),
                notes: SQLiteDatabase.columnString(stmt, index: 3),
                estimatedPages: SQLiteDatabase.columnInt(stmt, index: 4),
                sortOrder: SQLiteDatabase.columnInt(stmt, index: 5),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 6),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    @discardableResult
    public func createScratchpadIdea(
        projectId: String,
        title: String,
        notes: String = "",
        estimatedPages: Int = 2
    ) throws -> StoryScratchpadIdea {
        let maxRows = try db.query(
            sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_scratchpad_ideas WHERE project_id = ?;",
            bindings: [projectId]
        ) { SQLiteDatabase.columnInt($0, index: 0) }
        let order = (maxRows.first ?? -1) + 1
        let now = Date().timeIntervalSince1970
        let idea = StoryScratchpadIdea(
            projectId: projectId,
            title: title,
            notes: notes,
            estimatedPages: max(1, estimatedPages),
            sortOrder: order,
            createdAt: now,
            updatedAt: now
        )
        try db.executeUpdate(
            sql: """
            INSERT INTO story_scratchpad_ideas (
                id, project_id, title, notes, estimated_pages, sort_order, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                idea.id,
                idea.projectId,
                idea.title,
                idea.notes,
                idea.estimatedPages,
                idea.sortOrder,
                idea.createdAt,
                idea.updatedAt
            ]
        )
        return idea
    }

    public func updateScratchpadIdea(_ idea: StoryScratchpadIdea) throws {
        let now = Date().timeIntervalSince1970
        try db.executeUpdate(
            sql: """
            UPDATE story_scratchpad_ideas
            SET title = ?, notes = ?, estimated_pages = ?, sort_order = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                idea.title,
                idea.notes,
                max(1, idea.estimatedPages),
                idea.sortOrder,
                now,
                idea.id
            ]
        )
    }

    public func deleteScratchpadIdea(id: String) throws {
        try db.executeUpdate(
            sql: "DELETE FROM story_scratchpad_ideas WHERE id = ?;",
            bindings: [id]
        )
    }

    @discardableResult
    public func promoteScratchpadIdeaToBeat(ideaId: String, targetChapterId: String) throws -> StoryBeat {
        try db.transaction {
            let ideas = try db.query(
                sql: """
                SELECT id, project_id, title, notes, estimated_pages, sort_order, created_at, updated_at
                FROM story_scratchpad_ideas
                WHERE id = ?;
                """,
                bindings: [ideaId]
            ) { stmt in
                StoryScratchpadIdea(
                    id: SQLiteDatabase.columnString(stmt, index: 0),
                    projectId: SQLiteDatabase.columnString(stmt, index: 1),
                    title: SQLiteDatabase.columnString(stmt, index: 2),
                    notes: SQLiteDatabase.columnString(stmt, index: 3),
                    estimatedPages: SQLiteDatabase.columnInt(stmt, index: 4),
                    sortOrder: SQLiteDatabase.columnInt(stmt, index: 5),
                    createdAt: SQLiteDatabase.columnDouble(stmt, index: 6),
                    updatedAt: SQLiteDatabase.columnDouble(stmt, index: 7)
                )
            }
            guard let idea = ideas.first else {
                throw SQLiteDatabase.DatabaseError.executionFailed("Scratchpad idea '\(ideaId)' not found.")
            }

            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_beats WHERE chapter_id = ?;",
                bindings: [targetChapterId]
            ) { SQLiteDatabase.columnInt($0, index: 0) }
            let nextOrder = (maxRows.first ?? -1) + 1

            let beat = StoryBeat(
                chapterId: targetChapterId,
                title: idea.title,
                description: idea.notes,
                sortOrder: nextOrder,
                targetPages: max(1, idea.estimatedPages),
                isRequired: true
            )
            try db.executeUpdate(
                sql: """
                INSERT INTO story_beats (
                    id, chapter_id, title, description, sort_order, target_pages, is_required, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                """,
                bindings: [
                    beat.id,
                    beat.chapterId,
                    beat.title,
                    beat.description,
                    beat.sortOrder,
                    beat.targetPages,
                    1,
                    beat.createdAt
                ]
            )
            try db.executeUpdate(
                sql: "DELETE FROM story_scratchpad_ideas WHERE id = ?;",
                bindings: [idea.id]
            )
            return beat
        }
    }

    @discardableResult
    public func addPlacement(
        beatId: String,
        assetId: String,
        notes: String = "",
        isSpeechBubbleDone: Bool = false
    ) throws -> StoryPlacement {
        let maxRows = try db.query(
            sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_placements WHERE beat_id = ?;",
            bindings: [beatId]
        ) { SQLiteDatabase.columnInt($0, index: 0) }
        let order = (maxRows.first ?? -1) + 1
        let placement = StoryPlacement(
            beatId: beatId,
            assetId: assetId,
            sortOrder: order,
            notes: notes,
            isSpeechBubbleDone: isSpeechBubbleDone
        )
        try db.executeUpdate(
            sql: "INSERT INTO story_placements (id, beat_id, asset_id, sort_order, notes, is_speech_bubble_done, created_at) VALUES (?, ?, ?, ?, ?, ?, ?);",
            bindings: [
                placement.id,
                placement.beatId,
                placement.assetId,
                placement.sortOrder,
                placement.notes,
                placement.isSpeechBubbleDone ? 1 : 0,
                placement.createdAt
            ]
        )
        return placement
    }

    public func removePlacement(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM story_placements WHERE id = ?;", bindings: [id])
    }

    public func updatePlacementNotes(placementId: String, notes: String) throws {
        try db.executeUpdate(
            sql: "UPDATE story_placements SET notes = ? WHERE id = ?;",
            bindings: [notes, placementId]
        )
    }

    public func setPlacementSpeechBubbleDone(placementId: String, done: Bool) throws {
        try db.executeUpdate(
            sql: "UPDATE story_placements SET is_speech_bubble_done = ? WHERE id = ?;",
            bindings: [done ? 1 : 0, placementId]
        )
    }

    public func setChapterPlacementsSpeechBubbleDone(chapterId: String, done: Bool) throws {
        try db.executeUpdate(
            sql: """
            UPDATE story_placements
            SET is_speech_bubble_done = ?
            WHERE beat_id IN (SELECT id FROM story_beats WHERE chapter_id = ?);
            """,
            bindings: [done ? 1 : 0, chapterId]
        )
    }

    public func movePlacementsForAsset(assetId: String, projectId: String, toBeatId: String) throws {
        try db.transaction {
            let bubbleRows = try db.query(
                sql: """
                SELECT COALESCE(MAX(sp.is_speech_bubble_done), 0)
                FROM story_placements sp
                JOIN story_beats sb ON sp.beat_id = sb.id
                JOIN story_chapters sc ON sb.chapter_id = sc.id
                WHERE sp.asset_id = ? AND sc.project_id = ?;
                """,
                bindings: [assetId, projectId]
            ) { SQLiteDatabase.columnBool($0, index: 0) }
            let preservedBubbleDone = bubbleRows.first ?? false

            try db.executeUpdate(
                sql: """
                DELETE FROM story_placements
                WHERE asset_id = ? AND beat_id IN (
                    SELECT sb.id FROM story_beats sb
                    JOIN story_chapters sc ON sb.chapter_id = sc.id
                    WHERE sc.project_id = ?
                );
                """,
                bindings: [assetId, projectId]
            )
            let maxRows = try db.query(
                sql: "SELECT COALESCE(MAX(sort_order), -1) FROM story_placements WHERE beat_id = ?;",
                bindings: [toBeatId]
            ) { SQLiteDatabase.columnInt($0, index: 0) }
            let nextOrder = (maxRows.first ?? -1) + 1
            try db.executeUpdate(
                sql: "INSERT INTO story_placements (id, beat_id, asset_id, sort_order, notes, is_speech_bubble_done, created_at) VALUES (?, ?, ?, ?, '', ?, ?);",
                bindings: [UUID().uuidString, toBeatId, assetId, nextOrder, preservedBubbleDone ? 1 : 0, Date().timeIntervalSince1970]
            )
        }
    }

    public func reorderPlacements(beatId: String, orderedIds: [String]) throws {
        try db.transaction {
            for (idx, pid) in orderedIds.enumerated() {
                try db.executeUpdate(
                    sql: "UPDATE story_placements SET sort_order = ? WHERE id = ? AND beat_id = ?;",
                    bindings: [idx, pid, beatId]
                )
            }
        }
    }

    public func placementLocations(forAssetId assetId: String, inProjectId projectId: String) throws -> [StoryPlacementLocation] {
        try db.query(
            sql: """
            SELECT sp.id, sc.id, sc.title, sb.id, sb.title
            FROM story_placements sp
            JOIN story_beats sb ON sp.beat_id = sb.id
            JOIN story_chapters sc ON sb.chapter_id = sc.id
            WHERE sp.asset_id = ? AND sc.project_id = ?
            ORDER BY sc.sort_order ASC, sb.sort_order ASC, sp.sort_order ASC;
            """,
            bindings: [assetId, projectId]
        ) { stmt in
            StoryPlacementLocation(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                chapterId: SQLiteDatabase.columnString(stmt, index: 1),
                chapterTitle: SQLiteDatabase.columnString(stmt, index: 2),
                beatId: SQLiteDatabase.columnString(stmt, index: 3),
                beatTitle: SQLiteDatabase.columnString(stmt, index: 4)
            )
        }
    }

    // MARK: - Story Motifs & Audit Dismissals

    public func fetchStoryMotifs(projectId: String) throws -> [StoryMotifRule] {
        try db.query(
            sql: """
            SELECT id, project_id, label, match_tags, match_in_notes_and_prompts, min_per_chapter, max_per_chapter, max_gap_chapters, created_at
            FROM project_story_motifs
            WHERE project_id = ?
            ORDER BY created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            let tagsJson = SQLiteDatabase.columnString(stmt, index: 3)
            let tags = (try? JSONDecoder().decode([String].self, from: Data(tagsJson.utf8))) ?? []
            let minVal: Int? = sqlite3_column_type(stmt, 5) != SQLITE_NULL ? SQLiteDatabase.columnInt(stmt, index: 5) : nil
            let maxVal: Int? = sqlite3_column_type(stmt, 6) != SQLITE_NULL ? SQLiteDatabase.columnInt(stmt, index: 6) : nil
            let gapVal: Int? = sqlite3_column_type(stmt, 7) != SQLITE_NULL ? SQLiteDatabase.columnInt(stmt, index: 7) : nil
            return StoryMotifRule(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                label: SQLiteDatabase.columnString(stmt, index: 2),
                matchTags: tags,
                matchInNotesAndPrompts: SQLiteDatabase.columnBool(stmt, index: 4),
                minPerChapter: minVal,
                maxPerChapter: maxVal,
                maxGapChapters: gapVal,
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 8)
            )
        }
    }

    public func upsertStoryMotif(_ motif: StoryMotifRule) throws {
        let tagsData = (try? JSONEncoder().encode(motif.matchTags)) ?? Data("[]".utf8)
        let tagsJson = String(data: tagsData, encoding: .utf8) ?? "[]"
        try db.executeUpdate(
            sql: """
            INSERT OR REPLACE INTO project_story_motifs (
                id, project_id, label, match_tags, match_in_notes_and_prompts,
                min_per_chapter, max_per_chapter, max_gap_chapters, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                motif.id,
                motif.projectId,
                motif.label,
                tagsJson,
                motif.matchInNotesAndPrompts ? 1 : 0,
                motif.minPerChapter,
                motif.maxPerChapter,
                motif.maxGapChapters,
                motif.createdAt
            ]
        )
    }

    public func deleteStoryMotif(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM project_story_motifs WHERE id = ?;", bindings: [id])
    }

    public func fetchDismissedAuditKeys(projectId: String) throws -> Set<String> {
        let rows = try db.query(
            sql: "SELECT finding_key FROM story_audit_dismissals WHERE project_id = ?;",
            bindings: [projectId]
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        return Set(rows)
    }

    public func setAuditFindingDismissed(projectId: String, findingKey: String, dismissed: Bool) throws {
        if dismissed {
            try db.executeUpdate(
                sql: "INSERT OR REPLACE INTO story_audit_dismissals (project_id, finding_key, created_at) VALUES (?, ?, ?);",
                bindings: [projectId, findingKey, Date().timeIntervalSince1970]
            )
        } else {
            try db.executeUpdate(
                sql: "DELETE FROM story_audit_dismissals WHERE project_id = ? AND finding_key = ?;",
                bindings: [projectId, findingKey]
            )
        }
    }

    public func clearDismissedAuditKeys(projectId: String) throws {
        try db.executeUpdate(sql: "DELETE FROM story_audit_dismissals WHERE project_id = ?;", bindings: [projectId])
    }

    public func fetchDismissedDuplicateClusterKeys(projectId: String) throws -> Set<String> {
        let rows = try db.query(
            sql: "SELECT cluster_key FROM vault_duplicate_dismissals WHERE project_id = ?;",
            bindings: [projectId]
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        return Set(rows)
    }

    public func setDuplicateClusterDismissed(projectId: String, clusterKey: String, dismissed: Bool) throws {
        if dismissed {
            try db.executeUpdate(
                sql: "INSERT OR REPLACE INTO vault_duplicate_dismissals (project_id, cluster_key, created_at) VALUES (?, ?, ?);",
                bindings: [projectId, clusterKey, Date().timeIntervalSince1970]
            )
        } else {
            try db.executeUpdate(
                sql: "DELETE FROM vault_duplicate_dismissals WHERE project_id = ? AND cluster_key = ?;",
                bindings: [projectId, clusterKey]
            )
        }
    }

    public func clearDismissedDuplicateClusterKeys(projectId: String) throws {
        try db.executeUpdate(sql: "DELETE FROM vault_duplicate_dismissals WHERE project_id = ?;", bindings: [projectId])
    }

    private func fetchAllAssetTagsMap() throws -> [String: [String]] {
        let rows = try db.query(sql: "SELECT asset_id, tag_name FROM asset_tags ORDER BY tag_name COLLATE NOCASE ASC;") { stmt in
            (SQLiteDatabase.columnString(stmt, index: 0), SQLiteDatabase.columnString(stmt, index: 1))
        }
        var map: [String: [String]] = [:]
        for (assetId, tag) in rows {
            map[assetId, default: []].append(tag)
        }
        return map
    }

    private func fetchAllAssetSecondaryCharactersMap() throws -> [String: [String]] {
        let rows = try db.query(sql: "SELECT asset_id, character_id FROM asset_secondary_characters ORDER BY rowid ASC;") { stmt in
            (SQLiteDatabase.columnString(stmt, index: 0), SQLiteDatabase.columnString(stmt, index: 1))
        }
        var map: [String: [String]] = [:]
        for (assetId, characterId) in rows {
            map[assetId, default: []].append(characterId)
        }
        return map
    }

    private func fetchAllAssetStoryChapterMap(projectId: String? = nil) throws -> [String: String] {
        let sql: String
        let bindings: [Any?]
        if let projectId, !projectId.isEmpty {
            sql = """
            SELECT sp.asset_id, sc.title
            FROM story_placements sp
            JOIN story_beats sb ON sp.beat_id = sb.id
            JOIN story_chapters sc ON sb.chapter_id = sc.id
            WHERE sc.project_id = ?
            ORDER BY sc.sort_order ASC, sb.sort_order ASC, sp.sort_order ASC;
            """
            bindings = [projectId]
        } else {
            sql = """
            SELECT sp.asset_id, sc.title
            FROM story_placements sp
            JOIN story_beats sb ON sp.beat_id = sb.id
            JOIN story_chapters sc ON sb.chapter_id = sc.id
            ORDER BY sc.sort_order ASC, sb.sort_order ASC, sp.sort_order ASC;
            """
            bindings = []
        }
        let rows = try db.query(sql: sql, bindings: bindings) { stmt in
            (SQLiteDatabase.columnString(stmt, index: 0), SQLiteDatabase.columnString(stmt, index: 1))
        }
        var map: [String: String] = [:]
        for (assetId, chapterTitle) in rows where map[assetId] == nil {
            map[assetId] = chapterTitle
        }
        return map
    }

    private func mapAsset(
        stmt: OpaquePointer,
        tagMap: [String: [String]],
        storyMap: [String: String],
        secondaryCharMap: [String: [String]] = [:]
    ) -> VaultAsset {
        let id = SQLiteDatabase.columnString(stmt, index: 0)
        let primaryCharId = SQLiteDatabase.columnOptionalString(stmt, index: 13)
        let secondaryIds = (secondaryCharMap[id] ?? []).filter { $0 != primaryCharId }
        return VaultAsset(
            id: id,
            shortId: SQLiteDatabase.columnString(stmt, index: 1),
            filename: SQLiteDatabase.columnString(stmt, index: 2),
            filePath: SQLiteDatabase.columnString(stmt, index: 3),
            originalFilename: SQLiteDatabase.columnString(stmt, index: 4),
            originalSha256: SQLiteDatabase.columnString(stmt, index: 5),
            currentSha256: SQLiteDatabase.columnString(stmt, index: 6),
            pixelHash: SQLiteDatabase.columnString(stmt, index: 7),
            dhash: SQLiteDatabase.columnUInt64(stmt, index: 8),
            width: SQLiteDatabase.columnInt(stmt, index: 9),
            height: SQLiteDatabase.columnInt(stmt, index: 10),
            fileSize: SQLiteDatabase.columnInt64(stmt, index: 11),
            fileExtension: SQLiteDatabase.columnString(stmt, index: 12),
            characterId: primaryCharId,
            secondaryCharacterIds: secondaryIds,
            projectId: SQLiteDatabase.columnOptionalString(stmt, index: 14),
            storyChapter: storyMap[id] ?? SQLiteDatabase.columnOptionalString(stmt, index: 15),
            rating: SQLiteDatabase.columnInt(stmt, index: 16),
            prompt: SQLiteDatabase.columnOptionalString(stmt, index: 17),
            negativePrompt: SQLiteDatabase.columnOptionalString(stmt, index: 18),
            modelName: SQLiteDatabase.columnOptionalString(stmt, index: 19),
            seed: SQLiteDatabase.columnOptionalString(stmt, index: 20),
            sourceTool: SQLiteDatabase.columnString(stmt, index: 21),
            createdAt: SQLiteDatabase.columnDouble(stmt, index: 22),
            updatedAt: SQLiteDatabase.columnDouble(stmt, index: 23),
            tags: tagMap[id] ?? []
        )
    }
}
