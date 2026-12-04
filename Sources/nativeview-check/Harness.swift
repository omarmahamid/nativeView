import Foundation
import MarketCore

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

struct Check {
    let name: String
    let body: @Sendable () async throws -> Void
}

func expect(_ condition: Bool, _ message: @autoclosure () -> String, line: Int = #line) throws {
    guard condition else { throw CheckFailure(description: "\(message()) (line \(line))") }
}

func expectEqual<Value: Equatable>(_ actual: Value, _ expected: Value, line: Int = #line) throws {
    guard actual == expected else { throw CheckFailure(description: "expected \(expected), got \(actual) (line \(line))") }
}

func expectClose(_ actual: Double?, _ expected: Double, tolerance: Double = 1e-6, line: Int = #line) throws {
    guard let actual, abs(actual - expected) <= tolerance else {
        throw CheckFailure(description: "expected \(expected), got \(String(describing: actual)) (line \(line))")
    }
}

func expectThrows<Failure: Error & Equatable>(_ expected: Failure, line: Int = #line, _ body: () async throws -> Void) async throws {
    do {
        try await body()
    } catch let error as Failure {
        guard error == expected else { throw CheckFailure(description: "expected \(expected), got \(error) (line \(line))") }
        return
    }
    throw CheckFailure(description: "expected \(expected) to be thrown (line \(line))")
}

func waitUntil(seconds: TimeInterval, _ condition: @Sendable () async -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return await condition()
}

func withTimeout<Value: Sendable>(seconds: TimeInterval, _ body: @escaping @Sendable () async throws -> Value) async throws -> Value {
    try await withThrowingTaskGroup(of: Value.self) { group in
        group.addTask { try await body() }
        group.addTask {
            try await Task.sleep(for: .seconds(seconds))
            throw CheckFailure(description: "timed out after \(Int(seconds))s")
        }
        guard let first = try await group.next() else { throw CheckFailure(description: "no result") }
        group.cancelAll()
        return first
    }
}

func run(_ checks: [Check]) async -> Int32 {
    var passed = 0
    var failed = 0
    for check in checks {
        do {
            try await check.body()
            passed += 1
            print("PASS  \(check.name)")
        } catch {
            failed += 1
            print("FAIL  \(check.name): \(error)")
        }
    }
    print("\(passed) passed, \(failed) failed, \(passed + failed) total")
    return failed == 0 ? 0 : 1
}

func temporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("nativeview-check-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
func reachedLive(_ store: QuoteStore, _ symbol: Symbol) -> Bool {
    store.status(for: symbol.venue) == .live && store.quote(for: symbol) != nil
}
