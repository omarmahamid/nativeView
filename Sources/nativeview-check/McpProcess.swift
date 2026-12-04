import Foundation
import MarketTools
import os

final class McpProcess: @unchecked Sendable {
    private let process = Process()
    private let input = Pipe()
    private let lines = OSAllocatedUnfairLock(initialState: [String]())
    private let diagnostics = OSAllocatedUnfairLock(initialState: "")
    private let consumed = OSAllocatedUnfairLock(initialState: 0)

    static var binary: URL {
        let checker = URL(fileURLWithPath: Bundle.main.executablePath ?? CommandLine.arguments[0])
        return checker.deletingLastPathComponent().appendingPathComponent("nativeview-mcp")
    }

    init(socketPath: String) throws {
        guard FileManager.default.isExecutableFile(atPath: Self.binary.path) else {
            throw CheckFailure(description: "nativeview-mcp not found next to the checker at \(Self.binary.path). Run swift build first.")
        }
        process.executableURL = Self.binary
        process.environment = ProcessInfo.processInfo.environment.merging([ToolSocketPath.environmentKey: socketPath]) { _, new in new }
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        let reader = output.fileHandleForReading
        Thread.detachNewThread { [lines] in
            var pending = Data()
            while true {
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                pending.append(chunk)
                while let newline = pending.firstIndex(of: UInt8(ascii: "\n")) {
                    let line = String(decoding: pending[pending.startIndex..<newline], as: UTF8.self)
                    pending.removeSubrange(pending.startIndex...newline)
                    lines.withLock { $0.append(line) }
                }
            }
        }
        let diagnosticReader = errors.fileHandleForReading
        Thread.detachNewThread { [diagnostics] in
            while true {
                let chunk = diagnosticReader.availableData
                if chunk.isEmpty { break }
                diagnostics.withLock { $0 += String(decoding: chunk, as: UTF8.self) }
            }
        }
    }

    var stdoutLines: [String] { lines.withLock { $0 } }
    var stderrText: String { diagnostics.withLock { $0 } }
    var processID: Int32 { process.processIdentifier }

    func sendRaw(_ text: String) {
        input.fileHandleForWriting.write(Data((text + "\n").utf8))
    }

    func send(_ message: ToolJSON) throws {
        sendRaw(String(decoding: try message.encoded(), as: UTF8.self))
    }

    func nextReply(seconds: TimeInterval = 15) async throws -> ToolJSON {
        let index = consumed.withLock { value -> Int in
            defer { value += 1 }
            return value
        }
        let arrived = await waitUntil(seconds: seconds) { lines.withLock { $0.count > index } }
        guard arrived, let line = lines.withLock({ $0.indices.contains(index) ? $0[index] : nil }) else {
            throw CheckFailure(description: "no reply \(index + 1) within \(Int(seconds))s, stderr: \(stderrText)")
        }
        return try ToolJSON(parsing: Data(line.utf8))
    }

    func request(_ method: String, _ params: ToolJSON = .null, id: ToolJSON = 1) async throws -> ToolJSON {
        var message: [String: ToolJSON] = ["jsonrpc": "2.0", "id": id, "method": .string(method)]
        if params != .null { message["params"] = params }
        try send(.object(message))
        let reply = try await nextReply()
        try expectEqual(reply["id"], id)
        try expectEqual(reply["jsonrpc"], "2.0")
        return reply
    }

    func callTool(_ name: String, _ arguments: ToolJSON = .null, id: ToolJSON = 1) async throws -> (text: String, isError: Bool) {
        let reply = try await request("tools/call", ["name": .string(name), "arguments": arguments], id: id)
        let result = try require(reply["result"], "result in \(reply)")
        guard case .array(let content)? = result["content"], let first = content.first else { throw CheckFailure(description: "content in \(reply)") }
        try expectEqual(first["type"], "text")
        return (try require(first["text"]?.stringValue, "text"), try require(result["isError"]?.boolValue, "isError"))
    }

    func finish() async -> Int32? {
        try? input.fileHandleForWriting.close()
        let exited = await waitUntil(seconds: 5) { !process.isRunning }
        if !exited { process.terminate() }
        return exited ? process.terminationStatus : nil
    }

    func kill() {
        if process.isRunning { process.terminate() }
    }
}
