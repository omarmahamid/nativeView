import Foundation
import SQLite3

public enum BarCacheError: Error, Sendable, Equatable {
    case sqlite(String)
}

public actor BarCache {
    private let connection: SQLiteConnection
    private var database: OpaquePointer { connection.handle }

    public init(directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var handle: OpaquePointer?
        let path = directory.appendingPathComponent("bars.sqlite").path
        guard sqlite3_open(path, &handle) == SQLITE_OK, let handle else {
            let reason = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "open failed"
            sqlite3_close(handle)
            throw BarCacheError.sqlite(reason)
        }
        connection = SQLiteConnection(handle)
        try SQLiteStatement.run(handle, """
            CREATE TABLE IF NOT EXISTS bars (
                symbol TEXT NOT NULL,
                bar_interval TEXT NOT NULL,
                ts INTEGER NOT NULL,
                open REAL NOT NULL,
                high REAL NOT NULL,
                low REAL NOT NULL,
                close REAL NOT NULL,
                volume REAL NOT NULL,
                PRIMARY KEY (symbol, bar_interval, ts)
            ) WITHOUT ROWID
            """)
    }

    public func upsert(_ bars: [Bar], symbol: Symbol, interval: BarInterval) throws {
        try SQLiteStatement.run(database, "BEGIN IMMEDIATE")
        do {
            let statement = try SQLiteStatement(database, """
                INSERT INTO bars (symbol, bar_interval, ts, open, high, low, close, volume)
                VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)
                ON CONFLICT (symbol, bar_interval, ts) DO UPDATE SET
                    open = excluded.open, high = excluded.high, low = excluded.low,
                    close = excluded.close, volume = excluded.volume
                """)
            for bar in bars {
                statement.bind(text: symbol.id, at: 1)
                statement.bind(text: interval.rawValue, at: 2)
                statement.bind(integer: Int64(bar.time.timeIntervalSince1970), at: 3)
                statement.bind(real: bar.open, at: 4)
                statement.bind(real: bar.high, at: 5)
                statement.bind(real: bar.low, at: 6)
                statement.bind(real: bar.close, at: 7)
                statement.bind(real: bar.volume, at: 8)
                try statement.stepToCompletion()
                statement.reset()
            }
            try SQLiteStatement.run(database, "COMMIT")
        } catch {
            try? SQLiteStatement.run(database, "ROLLBACK")
            throw error
        }
    }

    public func load(symbol: Symbol, interval: BarInterval, limit: Int, before: Date? = nil) throws -> [Bar] {
        let statement = try SQLiteStatement(database, """
            SELECT ts, open, high, low, close, volume FROM bars
            WHERE symbol = ?1 AND bar_interval = ?2 AND ts < ?4
            ORDER BY ts DESC LIMIT ?3
            """)
        statement.bind(text: symbol.id, at: 1)
        statement.bind(text: interval.rawValue, at: 2)
        statement.bind(integer: Int64(max(limit, 0)), at: 3)
        statement.bind(integer: before.map { Int64($0.timeIntervalSince1970) } ?? Int64.max, at: 4)
        var newestFirst: [Bar] = []
        while try statement.stepRow() {
            newestFirst.append(Bar(
                time: Date(timeIntervalSince1970: TimeInterval(statement.integer(at: 0))),
                open: statement.real(at: 1),
                high: statement.real(at: 2),
                low: statement.real(at: 3),
                close: statement.real(at: 4),
                volume: statement.real(at: 5)
            ))
        }
        return newestFirst.reversed()
    }
}
