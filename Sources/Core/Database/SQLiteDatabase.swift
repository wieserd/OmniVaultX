import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SQLiteDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSRecursiveLock()
    private var transactionDepth: Int = 0

    public enum DatabaseError: LocalizedError {
        case openFailed(String)
        case prepareFailed(String)
        case stepFailed(String)
        case executionFailed(String)

        public var errorDescription: String? {
            switch self {
            case .openFailed(let msg): return "Failed to open database: \(msg)"
            case .prepareFailed(let msg): return "Failed to prepare SQL: \(msg)"
            case .stepFailed(let msg): return "Failed to step SQL: \(msg)"
            case .executionFailed(let msg): return "SQL execution error: \(msg)"
            }
        }
    }

    public init(path: String) throws {
        var dbPointer: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(path, &dbPointer, flags, nil) != SQLITE_OK {
            let errorMsg = dbPointer != nil ? String(cString: sqlite3_errmsg(dbPointer)) : "Unknown error"
            if let ptr = dbPointer { sqlite3_close_v2(ptr) }
            throw DatabaseError.openFailed(errorMsg)
        }
        self.db = dbPointer

        try execute(sql: "PRAGMA journal_mode = WAL;")
        try execute(sql: "PRAGMA foreign_keys = ON;")
        try execute(sql: "PRAGMA synchronous = NORMAL;")
        try execute(sql: "PRAGMA busy_timeout = 5000;")
    }

    deinit {
        lock.lock()
        defer { lock.unlock() }
        if let db = db {
            sqlite3_close_v2(db)
            self.db = nil
        }
    }

    public func execute(sql: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db = self.db else { throw DatabaseError.openFailed("Database handle is nil") }
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let message = errMsg != nil ? String(cString: errMsg!) : "Unknown error"
            sqlite3_free(errMsg)
            throw DatabaseError.executionFailed(message)
        }
    }

    public func transaction<T>(_ block: () throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }

        let currentDepth = transactionDepth
        if currentDepth == 0 {
            try executeRaw(sql: "BEGIN IMMEDIATE;")
            transactionDepth = 1
            defer { transactionDepth = 0 }
            do {
                let result = try block()
                try executeRaw(sql: "COMMIT;")
                return result
            } catch {
                try? executeRaw(sql: "ROLLBACK;")
                throw error
            }
        } else {
            let savepointName = "sp_\(currentDepth)"
            try executeRaw(sql: "SAVEPOINT \(savepointName);")
            transactionDepth = currentDepth + 1
            defer { transactionDepth = currentDepth }
            do {
                let result = try block()
                try executeRaw(sql: "RELEASE SAVEPOINT \(savepointName);")
                return result
            } catch {
                try? executeRaw(sql: "ROLLBACK TO SAVEPOINT \(savepointName);")
                try? executeRaw(sql: "RELEASE SAVEPOINT \(savepointName);")
                throw error
            }
        }
    }

    private func executeRaw(sql: String) throws {
        guard let db = self.db else { throw DatabaseError.openFailed("Database handle is nil") }
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let message = errMsg != nil ? String(cString: errMsg!) : "Unknown error"
            sqlite3_free(errMsg)
            throw DatabaseError.executionFailed(message)
        }
    }

    public func query<T>(sql: String, bindings: [Any?] = [], transform: (OpaquePointer) throws -> T) throws -> [T] {
        lock.lock()
        defer { lock.unlock() }
        guard let db = self.db else { throw DatabaseError.openFailed("Database handle is nil") }
        var statement: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) != SQLITE_OK {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw DatabaseError.prepareFailed("\(errorMsg) [SQL: \(sql)]")
        }
        defer { sqlite3_finalize(statement) }

        bindParameters(statement: statement, bindings: bindings)

        var results: [T] = []
        while true {
            let stepResult = sqlite3_step(statement)
            if stepResult == SQLITE_ROW {
                if let stmt = statement {
                    results.append(try transform(stmt))
                }
            } else if stepResult == SQLITE_DONE {
                break
            } else {
                let errorMsg = String(cString: sqlite3_errmsg(db))
                throw DatabaseError.stepFailed("\(errorMsg) [SQL: \(sql)]")
            }
        }
        return results
    }

    public func executeUpdate(sql: String, bindings: [Any?] = []) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db = self.db else { throw DatabaseError.openFailed("Database handle is nil") }
        var statement: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) != SQLITE_OK {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw DatabaseError.prepareFailed("\(errorMsg) [SQL: \(sql)]")
        }
        defer { sqlite3_finalize(statement) }

        bindParameters(statement: statement, bindings: bindings)

        let stepResult = sqlite3_step(statement)
        if stepResult != SQLITE_DONE && stepResult != SQLITE_ROW {
            let errorMsg = String(cString: sqlite3_errmsg(db))
            throw DatabaseError.stepFailed("\(errorMsg) [SQL: \(sql)]")
        }
    }

    private func bindParameters(statement: OpaquePointer?, bindings: [Any?]) {
        for (index, binding) in bindings.enumerated() {
            let colIndex = Int32(index + 1)
            guard let value = binding else {
                sqlite3_bind_null(statement, colIndex)
                continue
            }
            switch value {
            case let str as String:
                sqlite3_bind_text(statement, colIndex, (str as NSString).utf8String, -1, SQLITE_TRANSIENT)
            case let int as Int:
                sqlite3_bind_int64(statement, colIndex, Int64(int))
            case let int64 as Int64:
                sqlite3_bind_int64(statement, colIndex, int64)
            case let uint64 as UInt64:
                sqlite3_bind_int64(statement, colIndex, Int64(bitPattern: uint64))
            case let dbl as Double:
                sqlite3_bind_double(statement, colIndex, dbl)
            case let bool as Bool:
                sqlite3_bind_int(statement, colIndex, bool ? 1 : 0)
            case let data as Data:
                _ = data.withUnsafeBytes { rawBuffer in
                    sqlite3_bind_blob(statement, colIndex, rawBuffer.baseAddress, Int32(data.count), SQLITE_TRANSIENT)
                }
            case is NSNull:
                sqlite3_bind_null(statement, colIndex)
            default:
                sqlite3_bind_text(statement, colIndex, "\(value)", -1, SQLITE_TRANSIENT)
            }
        }
    }

    // MARK: - Online Backup & Live Restore

    public func backup(toPath destinationPath: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let sourceDB = self.db else {
            throw DatabaseError.openFailed("Database handle is nil")
        }

        let fm = FileManager.default
        let destURL = URL(fileURLWithPath: destinationPath)
        try fm.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        for candidate in [
            destinationPath,
            destinationPath + "-wal",
            destinationPath + "-shm"
        ] where fm.fileExists(atPath: candidate) {
            try? fm.removeItem(atPath: candidate)
        }

        var destPtr: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        if sqlite3_open_v2(destinationPath, &destPtr, flags, nil) != SQLITE_OK {
            let msg = destPtr != nil ? String(cString: sqlite3_errmsg(destPtr)) : "Unknown error"
            if let ptr = destPtr { sqlite3_close_v2(ptr) }
            throw DatabaseError.openFailed("Backup target error: \(msg)")
        }
        guard let destDB = destPtr else {
            throw DatabaseError.openFailed("Backup destination handle is nil")
        }
        defer {
            sqlite3_close_v2(destDB)
            for sidecar in [destinationPath + "-wal", destinationPath + "-shm"] where fm.fileExists(atPath: sidecar) {
                try? fm.removeItem(atPath: sidecar)
            }
        }

        guard let backupHandle = sqlite3_backup_init(destDB, "main", sourceDB, "main") else {
            let msg = String(cString: sqlite3_errmsg(destDB))
            throw DatabaseError.executionFailed("sqlite3_backup_init failed: \(msg)")
        }

        let stepRC = sqlite3_backup_step(backupHandle, -1)
        let finishRC = sqlite3_backup_finish(backupHandle)
        guard stepRC == SQLITE_DONE && finishRC == SQLITE_OK else {
            let msg = String(cString: sqlite3_errmsg(destDB))
            throw DatabaseError.executionFailed("Backup step/finish failed (\(stepRC)/\(finishRC)): \(msg)")
        }

        // Convert destination to standalone rollback journal mode so snapshot is a clean single file.
        _ = sqlite3_exec(destDB, "PRAGMA journal_mode = DELETE;", nil, nil, nil)
    }

    public func restore(fromPath sourcePath: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let liveDB = self.db else {
            throw DatabaseError.openFailed("Database handle is nil")
        }
        guard FileManager.default.fileExists(atPath: sourcePath) else {
            throw DatabaseError.openFailed("Backup file does not exist.")
        }

        var srcPtr: OpaquePointer?
        if sqlite3_open_v2(sourcePath, &srcPtr, SQLITE_OPEN_READONLY, nil) != SQLITE_OK {
            let msg = srcPtr != nil ? String(cString: sqlite3_errmsg(srcPtr)) : "Unknown error"
            if let ptr = srcPtr { sqlite3_close_v2(ptr) }
            throw DatabaseError.openFailed("Invalid SQLite backup file: \(msg)")
        }
        guard let srcDB = srcPtr else {
            throw DatabaseError.openFailed("Backup source handle is nil")
        }
        defer { sqlite3_close_v2(srcDB) }

        // Integrity check on source backup
        var checkStmt: OpaquePointer?
        guard sqlite3_prepare_v2(srcDB, "PRAGMA quick_check;", -1, &checkStmt, nil) == SQLITE_OK else {
            let msg = String(cString: sqlite3_errmsg(srcDB))
            throw DatabaseError.executionFailed("Not a valid OmniVaultX backup: \(msg)")
        }
        var checkStatus = ""
        if sqlite3_step(checkStmt) == SQLITE_ROW, let cStr = sqlite3_column_text(checkStmt, 0) {
            checkStatus = String(cString: cStr).lowercased()
        }
        sqlite3_finalize(checkStmt)
        guard checkStatus == "ok" else {
            throw DatabaseError.executionFailed("Backup failed integrity check: \(checkStatus)")
        }

        // Ensure it looks like an OmniVaultX database (must have projects & assets tables)
        var tableStmt: OpaquePointer?
        guard sqlite3_prepare_v2(
            srcDB,
            "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name IN ('projects', 'assets');",
            -1,
            &tableStmt,
            nil
        ) == SQLITE_OK else {
            throw DatabaseError.executionFailed("Could not inspect backup schema.")
        }
        var tableCount = 0
        if sqlite3_step(tableStmt) == SQLITE_ROW {
            tableCount = Int(sqlite3_column_int64(tableStmt, 0))
        }
        sqlite3_finalize(tableStmt)
        guard tableCount == 2 else {
            throw DatabaseError.executionFailed("Selected file is not an OmniVaultX database backup.")
        }

        guard let backupHandle = sqlite3_backup_init(liveDB, "main", srcDB, "main") else {
            let msg = String(cString: sqlite3_errmsg(liveDB))
            throw DatabaseError.executionFailed("Restore init failed: \(msg)")
        }

        let stepRC = sqlite3_backup_step(backupHandle, -1)
        let finishRC = sqlite3_backup_finish(backupHandle)
        guard stepRC == SQLITE_DONE && finishRC == SQLITE_OK else {
            let msg = String(cString: sqlite3_errmsg(liveDB))
            throw DatabaseError.executionFailed("Restore failed (\(stepRC)/\(finishRC)): \(msg)")
        }

        _ = sqlite3_exec(liveDB, "PRAGMA foreign_keys = ON;", nil, nil, nil)
    }

    // MARK: - Column Helpers

    public static func columnString(_ stmt: OpaquePointer, index: Int32) -> String {
        guard let cStr = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: cStr)
    }

    public static func columnOptionalString(_ stmt: OpaquePointer, index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let cStr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cStr)
    }

    public static func columnInt(_ stmt: OpaquePointer, index: Int32) -> Int {
        Int(sqlite3_column_int64(stmt, index))
    }

    public static func columnInt64(_ stmt: OpaquePointer, index: Int32) -> Int64 {
        sqlite3_column_int64(stmt, index)
    }

    public static func columnUInt64(_ stmt: OpaquePointer, index: Int32) -> UInt64 {
        UInt64(bitPattern: sqlite3_column_int64(stmt, index))
    }

    public static func columnBool(_ stmt: OpaquePointer, index: Int32) -> Bool {
        sqlite3_column_int(stmt, index) != 0
    }

    public static func columnDouble(_ stmt: OpaquePointer, index: Int32) -> Double {
        sqlite3_column_double(stmt, index)
    }

    public static func columnOptionalInt(_ stmt: OpaquePointer, index: Int32) -> Int? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(stmt, index))
    }

    public static func columnOptionalDouble(_ stmt: OpaquePointer, index: Int32) -> Double? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(stmt, index)
    }
}
