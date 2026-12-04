import Foundation
import SQLite3

final class SQLiteStatement {
    private let database: OpaquePointer
    private let statement: OpaquePointer

    init(_ database: OpaquePointer, _ sql: String) throws {
        var handle: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &handle, nil) == SQLITE_OK, let handle else {
            throw BarCacheError.sqlite(String(cString: sqlite3_errmsg(database)))
        }
        self.database = database
        statement = handle
    }

    deinit {
        sqlite3_finalize(statement)
    }

    static func run(_ database: OpaquePointer, _ sql: String) throws {
        let statement = try SQLiteStatement(database, sql)
        try statement.stepToCompletion()
    }

    func bind(text: String, at index: Int32) {
        sqlite3_bind_text(statement, index, text, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }

    func bind(integer: Int64, at index: Int32) {
        sqlite3_bind_int64(statement, index, integer)
    }

    func bind(real: Double, at index: Int32) {
        sqlite3_bind_double(statement, index, real)
    }

    func stepToCompletion() throws {
        let code = sqlite3_step(statement)
        guard code == SQLITE_DONE || code == SQLITE_ROW else {
            throw BarCacheError.sqlite(String(cString: sqlite3_errmsg(database)))
        }
    }

    func stepRow() throws -> Bool {
        let code = sqlite3_step(statement)
        switch code {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default: throw BarCacheError.sqlite(String(cString: sqlite3_errmsg(database)))
        }
    }

    func reset() {
        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
    }

    func integer(at column: Int32) -> Int64 {
        sqlite3_column_int64(statement, column)
    }

    func real(at column: Int32) -> Double {
        sqlite3_column_double(statement, column)
    }
}

final class SQLiteConnection: @unchecked Sendable {
    let handle: OpaquePointer

    init(_ handle: OpaquePointer) {
        self.handle = handle
    }

    deinit {
        sqlite3_close(handle)
    }
}
