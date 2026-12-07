import Foundation

// MARK: - SceneLab (Workspace 4) Isolated Schema & Repository Extensions

extension VaultRepository {

    public func setupSceneLabSchema() throws {
        try db.execute(sql: """
            CREATE TABLE IF NOT EXISTS sl_projects (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                genre TEXT NOT NULL DEFAULT '',
                tags_json TEXT NOT NULL DEFAULT '[]',
                initial_ideas TEXT NOT NULL DEFAULT '',
                project_rules TEXT NOT NULL DEFAULT '',
                is_archived INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS sl_elements (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES sl_projects(id) ON DELETE CASCADE,
                name TEXT NOT NULL,
                element_type TEXT NOT NULL DEFAULT 'concept',
                description TEXT NOT NULL DEFAULT '',
                tags_json TEXT NOT NULL DEFAULT '[]',
                parent_id TEXT,
                source TEXT NOT NULL DEFAULT 'userCreated',
                status TEXT NOT NULL DEFAULT 'unresolved',
                generation_mode TEXT,
                is_in_outline INTEGER NOT NULL DEFAULT 0,
                outline_order INTEGER NOT NULL DEFAULT 0,
                outline_section TEXT NOT NULL DEFAULT 'Main Sequence',
                notes TEXT NOT NULL DEFAULT '',
                profile_json TEXT NOT NULL DEFAULT '{}',
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_sl_elements_project ON sl_elements(project_id, created_at);
            CREATE INDEX IF NOT EXISTS idx_sl_elements_parent ON sl_elements(project_id, parent_id);

            CREATE TABLE IF NOT EXISTS sl_relationships (
                id TEXT PRIMARY KEY,
                project_id TEXT NOT NULL REFERENCES sl_projects(id) ON DELETE CASCADE,
                source_element_id TEXT NOT NULL REFERENCES sl_elements(id) ON DELETE CASCADE,
                target_element_id TEXT NOT NULL REFERENCES sl_elements(id) ON DELETE CASCADE,
                relation_type TEXT NOT NULL DEFAULT 'connectsTo',
                custom_label TEXT NOT NULL DEFAULT '',
                note TEXT NOT NULL DEFAULT '',
                created_at REAL NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_sl_relationships_project ON sl_relationships(project_id);

            CREATE TABLE IF NOT EXISTS sl_dismissed_issues (
                project_id TEXT NOT NULL REFERENCES sl_projects(id) ON DELETE CASCADE,
                issue_key TEXT NOT NULL,
                created_at REAL NOT NULL,
                PRIMARY KEY (project_id, issue_key)
            );

            CREATE TABLE IF NOT EXISTS sl_pool_items (
                id TEXT PRIMARY KEY,
                category TEXT NOT NULL,
                text TEXT NOT NULL,
                tags_json TEXT NOT NULL DEFAULT '[]',
                weight REAL NOT NULL DEFAULT 1.0,
                compatibility_json TEXT NOT NULL DEFAULT '[]',
                exclusions_json TEXT NOT NULL DEFAULT '[]',
                is_built_in INTEGER NOT NULL DEFAULT 0,
                is_excluded INTEGER NOT NULL DEFAULT 0,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                is_adult_themed INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );

            CREATE TABLE IF NOT EXISTS sl_premise_records (
                id TEXT PRIMARY KEY,
                project_id TEXT REFERENCES sl_projects(id) ON DELETE SET NULL,
                payload_json TEXT NOT NULL,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                is_saved INTEGER NOT NULL DEFAULT 0,
                is_rejected INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_sl_premises_created ON sl_premise_records(created_at DESC);

            CREATE TABLE IF NOT EXISTS sl_generation_records (
                id TEXT PRIMARY KEY,
                project_id TEXT REFERENCES sl_projects(id) ON DELETE CASCADE,
                payload_json TEXT NOT NULL,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_sl_gen_records_proj ON sl_generation_records(project_id, created_at DESC);
        """)
    }

    // MARK: - Projects

    public func fetchSceneLabProjects(includeArchived: Bool = true) throws -> [SLProject] {
        let sql = includeArchived
            ? """
              SELECT id, title, description, genre, tags_json, initial_ideas, project_rules, is_archived, created_at, updated_at
              FROM sl_projects
              ORDER BY updated_at DESC, created_at DESC;
              """
            : """
              SELECT id, title, description, genre, tags_json, initial_ideas, project_rules, is_archived, created_at, updated_at
              FROM sl_projects
              WHERE is_archived = 0
              ORDER BY updated_at DESC, created_at DESC;
              """
        return try db.query(sql: sql) { stmt in
            SLProject(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                title: SQLiteDatabase.columnString(stmt, index: 1),
                description: SQLiteDatabase.columnString(stmt, index: 2),
                genre: SQLiteDatabase.columnString(stmt, index: 3),
                tags: Self.decodeSLStringArray(SQLiteDatabase.columnString(stmt, index: 4)),
                initialIdeas: SQLiteDatabase.columnString(stmt, index: 5),
                projectRules: SQLiteDatabase.columnString(stmt, index: 6),
                isArchived: SQLiteDatabase.columnInt(stmt, index: 7) != 0,
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 8),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 9)
            )
        }
    }

    @discardableResult
    public func createSceneLabProject(
        title: String,
        description: String = "",
        genre: String = "",
        tags: [String] = [],
        initialIdeas: String = "",
        projectRules: String = ""
    ) throws -> SLProject {
        let now = Date().timeIntervalSince1970
        let project = SLProject(
            title: title,
            description: description,
            genre: genre,
            tags: tags,
            initialIdeas: initialIdeas,
            projectRules: projectRules,
            isArchived: false,
            createdAt: now,
            updatedAt: now
        )
        try db.executeUpdate(
            sql: """
            INSERT INTO sl_projects (
                id, title, description, genre, tags_json, initial_ideas, project_rules, is_archived, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?);
            """,
            bindings: [
                project.id,
                project.title,
                project.description,
                project.genre,
                Self.encodeSLJSON(project.tags, fallback: "[]"),
                project.initialIdeas,
                project.projectRules,
                project.createdAt,
                project.updatedAt
            ]
        )
        return project
    }

    public func updateSceneLabProject(_ project: SLProject) throws {
        let now = Date().timeIntervalSince1970
        try db.executeUpdate(
            sql: """
            UPDATE sl_projects
            SET title = ?, description = ?, genre = ?, tags_json = ?, initial_ideas = ?, project_rules = ?, is_archived = ?, updated_at = ?
            WHERE id = ?;
            """,
            bindings: [
                project.title,
                project.description,
                project.genre,
                Self.encodeSLJSON(project.tags, fallback: "[]"),
                project.initialIdeas,
                project.projectRules,
                project.isArchived ? 1 : 0,
                now,
                project.id
            ]
        )
    }

    @discardableResult
    public func duplicateSceneLabProject(id: String) throws -> SLProject {
        try db.transaction {
            let projects = try fetchSceneLabProjects(includeArchived: true)
            guard let source = projects.first(where: { $0.id == id }) else {
                throw SQLiteDatabase.DatabaseError.executionFailed("SceneLab project '\(id)' not found.")
            }
            let elements = try fetchSceneLabElements(projectId: id)
            let relationships = try fetchSceneLabRelationships(projectId: id)

            let now = Date().timeIntervalSince1970
            let copyProj = SLProject(
                title: "\(source.title) Copy",
                description: source.description,
                genre: source.genre,
                tags: source.tags,
                initialIdeas: source.initialIdeas,
                projectRules: source.projectRules,
                isArchived: false,
                createdAt: now,
                updatedAt: now
            )

            try db.executeUpdate(
                sql: """
                INSERT INTO sl_projects (
                    id, title, description, genre, tags_json, initial_ideas, project_rules, is_archived, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?);
                """,
                bindings: [
                    copyProj.id,
                    copyProj.title,
                    copyProj.description,
                    copyProj.genre,
                    Self.encodeSLJSON(copyProj.tags, fallback: "[]"),
                    copyProj.initialIdeas,
                    copyProj.projectRules,
                    copyProj.createdAt,
                    copyProj.updatedAt
                ]
            )

            var elementIdMap: [String: String] = [:]
            for el in elements {
                elementIdMap[el.id] = UUID().uuidString
            }

            for el in elements {
                let newId = elementIdMap[el.id] ?? UUID().uuidString
                let newParentId = el.parentId.flatMap { elementIdMap[$0] }
                let cloned = SLStoryElement(
                    id: newId,
                    projectId: copyProj.id,
                    name: el.name,
                    type: el.type,
                    description: el.description,
                    tags: el.tags,
                    parentId: newParentId,
                    source: el.source,
                    status: el.status,
                    generationMode: el.generationMode,
                    isInOutline: el.isInOutline,
                    outlineOrder: el.outlineOrder,
                    outlineSection: el.outlineSection,
                    notes: el.notes,
                    profileFields: el.profileFields,
                    createdAt: el.createdAt,
                    updatedAt: now
                )
                try insertSceneLabElementLocked(cloned)
            }

            for rel in relationships {
                guard let newSrc = elementIdMap[rel.sourceElementId],
                      let newDst = elementIdMap[rel.targetElementId] else {
                    continue
                }
                let clonedRel = SLRelationship(
                    projectId: copyProj.id,
                    sourceElementId: newSrc,
                    targetElementId: newDst,
                    type: rel.type,
                    customLabel: rel.customLabel,
                    note: rel.note,
                    createdAt: rel.createdAt
                )
                try insertSceneLabRelationshipLocked(clonedRel)
            }

            return copyProj
        }
    }

    public func deleteSceneLabProject(id: String) throws {
        try db.executeUpdate(
            sql: "DELETE FROM sl_projects WHERE id = ?;",
            bindings: [id]
        )
    }

    // MARK: - Elements & Branches

    public func fetchSceneLabElements(projectId: String) throws -> [SLStoryElement] {
        try db.query(
            sql: """
            SELECT id, project_id, name, element_type, description, tags_json, parent_id,
                   source, status, generation_mode, is_in_outline, outline_order,
                   outline_section, notes, profile_json, created_at, updated_at
            FROM sl_elements
            WHERE project_id = ?
            ORDER BY created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            let typeRaw = SQLiteDatabase.columnString(stmt, index: 3)
            let sourceRaw = SQLiteDatabase.columnString(stmt, index: 7)
            let statusRaw = SQLiteDatabase.columnString(stmt, index: 8)
            return SLStoryElement(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                name: SQLiteDatabase.columnString(stmt, index: 2),
                type: SLElementType(rawValue: typeRaw) ?? .concept,
                description: SQLiteDatabase.columnString(stmt, index: 4),
                tags: Self.decodeSLStringArray(SQLiteDatabase.columnString(stmt, index: 5)),
                parentId: SQLiteDatabase.columnOptionalString(stmt, index: 6),
                source: SLElementSource(rawValue: sourceRaw) ?? .userCreated,
                status: SLBranchStatus(rawValue: statusRaw) ?? .unresolved,
                generationMode: SQLiteDatabase.columnOptionalString(stmt, index: 9),
                isInOutline: SQLiteDatabase.columnInt(stmt, index: 10) != 0,
                outlineOrder: SQLiteDatabase.columnInt(stmt, index: 11),
                outlineSection: SQLiteDatabase.columnString(stmt, index: 12),
                notes: SQLiteDatabase.columnString(stmt, index: 13),
                profileFields: Self.decodeSLProfileMap(SQLiteDatabase.columnString(stmt, index: 14)),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 15),
                updatedAt: SQLiteDatabase.columnDouble(stmt, index: 16)
            )
        }
    }

    public func createSceneLabElement(_ element: SLStoryElement) throws {
        try db.transaction {
            try insertSceneLabElementLocked(element)
            try touchSceneLabProjectLocked(projectId: element.projectId)
        }
    }

    private func insertSceneLabElementLocked(_ element: SLStoryElement) throws {
        try db.executeUpdate(
            sql: """
            INSERT INTO sl_elements (
                id, project_id, name, element_type, description, tags_json, parent_id,
                source, status, generation_mode, is_in_outline, outline_order,
                outline_section, notes, profile_json, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                element.id,
                element.projectId,
                element.name,
                element.type.rawValue,
                element.description,
                Self.encodeSLJSON(element.tags, fallback: "[]"),
                element.parentId,
                element.source.rawValue,
                element.status.rawValue,
                element.generationMode,
                element.isInOutline ? 1 : 0,
                element.outlineOrder,
                element.outlineSection,
                element.notes,
                Self.encodeSLJSON(element.profileFields, fallback: "{}"),
                element.createdAt,
                element.updatedAt
            ]
        )
    }

    public func updateSceneLabElement(_ element: SLStoryElement) throws {
        let now = Date().timeIntervalSince1970
        try db.transaction {
            try db.executeUpdate(
                sql: """
                UPDATE sl_elements
                SET name = ?, element_type = ?, description = ?, tags_json = ?, parent_id = ?,
                    source = ?, status = ?, generation_mode = ?, is_in_outline = ?, outline_order = ?,
                    outline_section = ?, notes = ?, profile_json = ?, updated_at = ?
                WHERE id = ?;
                """,
                bindings: [
                    element.name,
                    element.type.rawValue,
                    element.description,
                    Self.encodeSLJSON(element.tags, fallback: "[]"),
                    element.parentId,
                    element.source.rawValue,
                    element.status.rawValue,
                    element.generationMode,
                    element.isInOutline ? 1 : 0,
                    element.outlineOrder,
                    element.outlineSection,
                    element.notes,
                    Self.encodeSLJSON(element.profileFields, fallback: "{}"),
                    now,
                    element.id
                ]
            )
            try touchSceneLabProjectLocked(projectId: element.projectId)
        }
    }

    public func deleteSceneLabElement(id: String, cascadeChildren: Bool = false) throws {
        try db.transaction {
            let rows = try db.query(
                sql: "SELECT project_id, parent_id FROM sl_elements WHERE id = ?;",
                bindings: [id]
            ) { stmt in
                (
                    SQLiteDatabase.columnString(stmt, index: 0),
                    SQLiteDatabase.columnOptionalString(stmt, index: 1)
                )
            }
            guard let (projectId, parentId) = rows.first else { return }

            if cascadeChildren {
                let allElements = try fetchSceneLabElements(projectId: projectId)
                var toDelete: Set<String> = [id]
                var grew = true
                while grew {
                    grew = false
                    for el in allElements where !toDelete.contains(el.id) {
                        if let pid = el.parentId, toDelete.contains(pid) {
                            toDelete.insert(el.id)
                            grew = true
                        }
                    }
                }
                for targetId in toDelete {
                    try db.executeUpdate(sql: "DELETE FROM sl_elements WHERE id = ?;", bindings: [targetId])
                }
            } else {
                // Reparent direct child branches up one level so no orphaned branches remain
                try db.executeUpdate(
                    sql: "UPDATE sl_elements SET parent_id = ? WHERE parent_id = ?;",
                    bindings: [parentId, id]
                )
                try db.executeUpdate(sql: "DELETE FROM sl_elements WHERE id = ?;", bindings: [id])
            }
            try touchSceneLabProjectLocked(projectId: projectId)
        }
    }

    public func reorderSceneLabOutline(projectId: String, orderedElementIds: [String]) throws {
        try db.transaction {
            for (idx, elId) in orderedElementIds.enumerated() {
                try db.executeUpdate(
                    sql: "UPDATE sl_elements SET outline_order = ? WHERE id = ? AND project_id = ?;",
                    bindings: [idx, elId, projectId]
                )
            }
            try touchSceneLabProjectLocked(projectId: projectId)
        }
    }

    // MARK: - Relationships

    public func fetchSceneLabRelationships(projectId: String) throws -> [SLRelationship] {
        try db.query(
            sql: """
            SELECT id, project_id, source_element_id, target_element_id, relation_type, custom_label, note, created_at
            FROM sl_relationships
            WHERE project_id = ?
            ORDER BY created_at ASC;
            """,
            bindings: [projectId]
        ) { stmt in
            let typeRaw = SQLiteDatabase.columnString(stmt, index: 4)
            return SLRelationship(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                projectId: SQLiteDatabase.columnString(stmt, index: 1),
                sourceElementId: SQLiteDatabase.columnString(stmt, index: 2),
                targetElementId: SQLiteDatabase.columnString(stmt, index: 3),
                type: SLRelationshipType(rawValue: typeRaw) ?? .connectsTo,
                customLabel: SQLiteDatabase.columnString(stmt, index: 5),
                note: SQLiteDatabase.columnString(stmt, index: 6),
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 7)
            )
        }
    }

    public func createSceneLabRelationship(_ rel: SLRelationship) throws {
        try db.transaction {
            try insertSceneLabRelationshipLocked(rel)
            try touchSceneLabProjectLocked(projectId: rel.projectId)
        }
    }

    private func insertSceneLabRelationshipLocked(_ rel: SLRelationship) throws {
        try db.executeUpdate(
            sql: """
            INSERT INTO sl_relationships (
                id, project_id, source_element_id, target_element_id, relation_type, custom_label, note, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                rel.id,
                rel.projectId,
                rel.sourceElementId,
                rel.targetElementId,
                rel.type.rawValue,
                rel.customLabel,
                rel.note,
                rel.createdAt
            ]
        )
    }

    public func deleteSceneLabRelationship(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM sl_relationships WHERE id = ?;", bindings: [id])
    }

    // MARK: - Dismissed Logic Issues

    public func fetchSceneLabDismissedIssues(projectId: String) throws -> Set<String> {
        let keys = try db.query(
            sql: "SELECT issue_key FROM sl_dismissed_issues WHERE project_id = ?;",
            bindings: [projectId]
        ) { stmt in
            SQLiteDatabase.columnString(stmt, index: 0)
        }
        return Set(keys)
    }

    public func setSceneLabIssueDismissed(projectId: String, issueKey: String, dismissed: Bool) throws {
        if dismissed {
            try db.executeUpdate(
                sql: "INSERT OR REPLACE INTO sl_dismissed_issues (project_id, issue_key, created_at) VALUES (?, ?, ?);",
                bindings: [projectId, issueKey, Date().timeIntervalSince1970]
            )
        } else {
            try db.executeUpdate(
                sql: "DELETE FROM sl_dismissed_issues WHERE project_id = ? AND issue_key = ?;",
                bindings: [projectId, issueKey]
            )
        }
    }

    // MARK: - Bundle Import

    @discardableResult
    public func importSceneLabBundle(_ bundle: SLProjectExportBundle) throws -> SLProject {
        try db.transaction {
            let now = Date().timeIntervalSince1970
            let importedProject = SLProject(
                title: bundle.project.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "Imported SceneLab Story"
                    : bundle.project.title,
                description: bundle.project.description,
                genre: bundle.project.genre,
                tags: bundle.project.tags,
                initialIdeas: bundle.project.initialIdeas,
                projectRules: bundle.project.projectRules,
                isArchived: false,
                createdAt: now,
                updatedAt: now
            )

            try db.executeUpdate(
                sql: """
                INSERT INTO sl_projects (
                    id, title, description, genre, tags_json, initial_ideas, project_rules, is_archived, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?, ?);
                """,
                bindings: [
                    importedProject.id,
                    importedProject.title,
                    importedProject.description,
                    importedProject.genre,
                    Self.encodeSLJSON(importedProject.tags, fallback: "[]"),
                    importedProject.initialIdeas,
                    importedProject.projectRules,
                    importedProject.createdAt,
                    importedProject.updatedAt
                ]
            )

            var idMap: [String: String] = [:]
            for el in bundle.elements {
                idMap[el.id] = UUID().uuidString
            }

            for el in bundle.elements {
                let newId = idMap[el.id] ?? UUID().uuidString
                let mapped = SLStoryElement(
                    id: newId,
                    projectId: importedProject.id,
                    name: el.name,
                    type: el.type,
                    description: el.description,
                    tags: el.tags,
                    parentId: el.parentId.flatMap { idMap[$0] },
                    source: el.source,
                    status: el.status,
                    generationMode: el.generationMode,
                    isInOutline: el.isInOutline,
                    outlineOrder: el.outlineOrder,
                    outlineSection: el.outlineSection,
                    notes: el.notes,
                    profileFields: el.profileFields,
                    createdAt: el.createdAt,
                    updatedAt: now
                )
                try insertSceneLabElementLocked(mapped)
            }

            for rel in bundle.relationships {
                guard let newSrc = idMap[rel.sourceElementId],
                      let newDst = idMap[rel.targetElementId] else {
                    continue
                }
                let mappedRel = SLRelationship(
                    projectId: importedProject.id,
                    sourceElementId: newSrc,
                    targetElementId: newDst,
                    type: rel.type,
                    customLabel: rel.customLabel,
                    note: rel.note,
                    createdAt: rel.createdAt
                )
                try insertSceneLabRelationshipLocked(mappedRel)
            }

            return importedProject
        }
    }

    // MARK: - Pool Overrides & Custom Items

    public func fetchSceneLabPoolOverrides() throws -> [SLPoolItem] {
        try db.query(
            sql: """
            SELECT id, category, text, tags_json, weight, compatibility_json, exclusions_json,
                   is_built_in, is_excluded, is_favorite, is_adult_themed, created_at
            FROM sl_pool_items
            ORDER BY created_at ASC, text ASC;
            """
        ) { stmt in
            let catRaw = SQLiteDatabase.columnString(stmt, index: 1)
            return SLPoolItem(
                id: SQLiteDatabase.columnString(stmt, index: 0),
                category: SLPoolCategory(rawValue: catRaw) ?? .custom,
                text: SQLiteDatabase.columnString(stmt, index: 2),
                tags: Self.decodeSLStringArray(SQLiteDatabase.columnString(stmt, index: 3)),
                weight: SQLiteDatabase.columnDouble(stmt, index: 4),
                compatibilityTags: Self.decodeSLStringArray(SQLiteDatabase.columnString(stmt, index: 5)),
                exclusions: Self.decodeSLStringArray(SQLiteDatabase.columnString(stmt, index: 6)),
                isBuiltIn: SQLiteDatabase.columnInt(stmt, index: 7) != 0,
                isExcluded: SQLiteDatabase.columnInt(stmt, index: 8) != 0,
                isFavorite: SQLiteDatabase.columnInt(stmt, index: 9) != 0,
                isAdultThemed: SQLiteDatabase.columnInt(stmt, index: 10) != 0,
                createdAt: SQLiteDatabase.columnDouble(stmt, index: 11)
            )
        }
    }

    public func upsertSceneLabPoolItem(_ item: SLPoolItem) throws {
        try db.executeUpdate(
            sql: """
            INSERT OR REPLACE INTO sl_pool_items (
                id, category, text, tags_json, weight, compatibility_json, exclusions_json,
                is_built_in, is_excluded, is_favorite, is_adult_themed, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                item.id,
                item.category.rawValue,
                item.text,
                Self.encodeSLJSON(item.tags, fallback: "[]"),
                item.weight,
                Self.encodeSLJSON(item.compatibilityTags, fallback: "[]"),
                Self.encodeSLJSON(item.exclusions, fallback: "[]"),
                item.isBuiltIn ? 1 : 0,
                item.isExcluded ? 1 : 0,
                item.isFavorite ? 1 : 0,
                item.isAdultThemed ? 1 : 0,
                item.createdAt
            ]
        )
    }

    public func deleteSceneLabPoolItem(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM sl_pool_items WHERE id = ?;", bindings: [id])
    }

    // MARK: - Premise Records

    public func fetchSceneLabPremiseRecords(limit: Int = 200) throws -> [SLPremiseRecord] {
        try db.query(
            sql: """
            SELECT payload_json
            FROM sl_premise_records
            ORDER BY created_at DESC
            LIMIT ?;
            """,
            bindings: [max(1, limit)]
        ) { stmt in
            let raw = SQLiteDatabase.columnString(stmt, index: 0)
            guard let data = raw.data(using: .utf8) else {
                throw SQLiteDatabase.DatabaseError.executionFailed("Invalid UTF-8 premise payload.")
            }
            return try JSONDecoder().decode(SLPremiseRecord.self, from: data)
        }
    }

    public func upsertSceneLabPremiseRecord(_ record: SLPremiseRecord) throws {
        let payload = Self.encodeSLJSON(record, fallback: "{}")
        try db.executeUpdate(
            sql: """
            INSERT OR REPLACE INTO sl_premise_records (
                id, project_id, payload_json, is_favorite, is_saved, is_rejected, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?);
            """,
            bindings: [
                record.id,
                record.projectId,
                payload,
                record.isFavorite ? 1 : 0,
                record.isSaved ? 1 : 0,
                record.isRejected ? 1 : 0,
                record.createdAt
            ]
        )
    }

    public func deleteSceneLabPremiseRecord(id: String) throws {
        try db.executeUpdate(sql: "DELETE FROM sl_premise_records WHERE id = ?;", bindings: [id])
    }

    public func clearSceneLabPremiseHistory(keepSavedAndFavorites: Bool = true) throws {
        if keepSavedAndFavorites {
            try db.execute(sql: "DELETE FROM sl_premise_records WHERE is_favorite = 0 AND is_saved = 0;")
        } else {
            try db.execute(sql: "DELETE FROM sl_premise_records;")
        }
    }

    // MARK: - Generation History Records

    public func fetchSceneLabGenerationRecords(projectId: String? = nil, limit: Int = 200) throws -> [SLGenerationRecord] {
        if let projectId {
            return try db.query(
                sql: """
                SELECT payload_json
                FROM sl_generation_records
                WHERE project_id = ?
                ORDER BY created_at DESC
                LIMIT ?;
                """,
                bindings: [projectId, max(1, limit)]
            ) { stmt in
                let raw = SQLiteDatabase.columnString(stmt, index: 0)
                guard let data = raw.data(using: .utf8) else {
                    throw SQLiteDatabase.DatabaseError.executionFailed("Invalid UTF-8 generation record.")
                }
                return try JSONDecoder().decode(SLGenerationRecord.self, from: data)
            }
        }
        return try db.query(
            sql: """
            SELECT payload_json
            FROM sl_generation_records
            ORDER BY created_at DESC
            LIMIT ?;
            """,
            bindings: [max(1, limit)]
        ) { stmt in
            let raw = SQLiteDatabase.columnString(stmt, index: 0)
            guard let data = raw.data(using: .utf8) else {
                throw SQLiteDatabase.DatabaseError.executionFailed("Invalid UTF-8 generation record.")
            }
            return try JSONDecoder().decode(SLGenerationRecord.self, from: data)
        }
    }

    public func upsertSceneLabGenerationRecord(_ record: SLGenerationRecord) throws {
        let payload = Self.encodeSLJSON(record, fallback: "{}")
        try db.executeUpdate(
            sql: """
            INSERT OR REPLACE INTO sl_generation_records (
                id, project_id, payload_json, is_favorite, created_at
            ) VALUES (?, ?, ?, ?, ?);
            """,
            bindings: [
                record.id,
                record.projectId,
                payload,
                record.isFavorite ? 1 : 0,
                record.createdAt
            ]
        )
    }

    public func clearSceneLabGenerationHistory(projectId: String? = nil, keepFavorites: Bool = true) throws {
        if let projectId {
            let sql = keepFavorites
                ? "DELETE FROM sl_generation_records WHERE project_id = ? AND is_favorite = 0;"
                : "DELETE FROM sl_generation_records WHERE project_id = ?;"
            try db.executeUpdate(sql: sql, bindings: [projectId])
        } else {
            let sql = keepFavorites
                ? "DELETE FROM sl_generation_records WHERE is_favorite = 0;"
                : "DELETE FROM sl_generation_records;"
            try db.execute(sql: sql)
        }
    }

    // MARK: - Helpers

    private func touchSceneLabProjectLocked(projectId: String) throws {
        try db.executeUpdate(
            sql: "UPDATE sl_projects SET updated_at = ? WHERE id = ?;",
            bindings: [Date().timeIntervalSince1970, projectId]
        )
    }

    private static func encodeSLJSON<T: Encodable>(_ value: T, fallback: String) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let str = String(data: data, encoding: .utf8) else {
            return fallback
        }
        return str
    }

    private static func decodeSLStringArray(_ raw: String) -> [String] {
        guard let data = raw.data(using: .utf8),
              let arr = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return arr
    }

    private static func decodeSLProfileMap(_ raw: String) -> [String: String] {
        guard let data = raw.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return dict
    }
}
