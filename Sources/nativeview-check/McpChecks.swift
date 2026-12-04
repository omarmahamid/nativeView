import Foundation
import MarketTools

enum McpChecks {
    static func withServedProcess(_ body: @Sendable (McpProcess, SyntheticHost) async throws -> Void) async throws {
        let path = shortSocketPath()
        let host = SyntheticHost()
        let server = ToolSocketServer(path: path, host: host)
        try server.start()
        defer { server.stop() }
        let process = try McpProcess(socketPath: path)
        defer { process.kill() }
        try await body(process, host)
        let status = await process.finish()
        try expectEqual(status, 0)
        try expect(process.stdoutLines.allSatisfy(isJSONRPCLine), "stdout carried a non-JSON-RPC line: \(process.stdoutLines.filter { !isJSONRPCLine($0) })")
    }

    static func isJSONRPCLine(_ line: String) -> Bool {
        guard let message = try? ToolJSON(parsing: Data(line.utf8)) else { return false }
        return message["jsonrpc"] == "2.0" && (message["result"] != nil || message["error"] != nil) && message["id"] != nil
    }

    static func errorCode(_ reply: ToolJSON) -> Int? {
        reply["error"]?["code"]?.intValue
    }

    static let all: [Check] = [
        Check(name: "nativeview-mcp initialize negotiates the protocol version and advertises tools") {
            try await withServedProcess { process, _ in
                for version in ["2025-06-18", "2025-03-26", "2024-11-05"] {
                    let reply = try await process.request("initialize", ["protocolVersion": .string(version), "capabilities": [:], "clientInfo": ["name": "check", "version": "0"]])
                    try expectEqual(reply["result"]?["protocolVersion"], .string(version))
                }
                for params: ToolJSON in [["protocolVersion": "1999-01-01"], ["protocolVersion": 5], [:], .null] {
                    let reply = try await process.request("initialize", params)
                    try expectEqual(reply["result"]?["protocolVersion"], "2025-06-18")
                }
                let reply = try await process.request("initialize", ["protocolVersion": "2025-06-18"], id: "init-1")
                let result = try require(reply["result"], "result")
                try expectEqual(result["serverInfo"]?["name"], "nativeview")
                try expectEqual(result["serverInfo"]?["version"], "0.1.0")
                try expectEqual(result["capabilities"]?["tools"], [:])
                let instructions = try require(result["instructions"]?.stringValue, "instructions")
                try expect(instructions.contains("nativeView") && instructions.contains("live market data"), instructions)
                let pong = try await process.request("ping", id: 9)
                try expectEqual(pong["result"], [:])
            }
        },
        Check(name: "nativeview-mcp tools/list returns all nine tools with schemas and read-only hints") {
            try await withServedProcess { process, _ in
                let reply = try await process.request("tools/list")
                guard case .array(let tools)? = reply["result"]?["tools"] else { throw CheckFailure(description: "tools array in \(reply)") }
                try expectEqual(tools.count, 9)
                try expectEqual(Set(tools.compactMap { $0["name"]?.stringValue }), Set(ToolName.allCases.map(\.rawValue)))
                for tool in tools {
                    let name = try require(tool["name"]?.stringValue, "name")
                    let spec = try require(ToolName(rawValue: name), "known \(name)").spec
                    try expectEqual(tool["description"], .string(spec.description))
                    try expectEqual(tool["inputSchema"], spec.inputSchema)
                    try expectEqual(tool["inputSchema"]?["type"], "object")
                    try expectEqual(tool["annotations"]?["readOnlyHint"], .bool(spec.readOnly))
                }
                let bars = try require(tools.first { $0["name"] == "get_bars" }, "get_bars")
                try expectEqual(bars["inputSchema"]?["required"], ["symbol", "interval"])
                try expectEqual(bars["inputSchema"]?["properties"]?["limit"]?["maximum"], 300)
                let write = tools.filter { $0["annotations"]?["readOnlyHint"] == false }.compactMap { $0["name"]?.stringValue }
                try expectEqual(Set(write), ["show_chart", "create_alert", "delete_alert"])
            }
        },
        Check(name: "nativeview-mcp tools/call serves every tool through the socket and reports failures as isError") {
            try await withServedProcess { process, host in
                for (index, spec) in ToolRegistry.all.enumerated() {
                    let sample = try require(ToolSamples.all[spec.name], "sample")
                    let outcome = try await process.callTool(spec.name.rawValue, sample.arguments, id: .number(Double(index)))
                    try expect(!outcome.isError && outcome.text.contains(sample.marker), "\(spec.name): \(outcome)")
                }
                try expectEqual(await host.callNames(), Set(ToolSamples.all.values.map(\.hostCall)))
                let unknown = try await process.callTool("frobnicate", [:])
                try expect(unknown.isError && unknown.text.contains("Unknown tool 'frobnicate'"), "\(unknown)")
                let missing = try await process.callTool("get_bars", ["symbol": "COINBASE:BTC-USD"])
                try expect(missing.isError && missing.text.contains("Missing required argument 'interval'"), "\(missing)")
                let range = try await process.callTool("get_bars", ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 301])
                try expect(range.isError && range.text.contains("from 1 to 300"), "\(range)")
                let symbol = try await process.callTool("get_quote", ["symbol": "BTC"])
                try expect(symbol.isError && symbol.text.contains("Invalid symbol"), "\(symbol)")
                let rejected = try await process.callTool("get_bars", ["symbol": "US:AAPL", "interval": "1d"])
                try expect(rejected.isError && rejected.text.contains("Alpaca API key"), "\(rejected)")
                let noArguments = try await process.request("tools/call", ["name": "get_watchlist"], id: "no-args")
                try expectEqual(noArguments["result"]?["isError"], false)
                let created = try await process.callTool("create_alert", ["symbol": "COINBASE:BTC-USD", "direction": "above", "price": 111])
                let listed = try await process.callTool("list_alerts")
                let id = try require(created.text.split(separator: " ").dropFirst(2).first.map { String($0.dropLast()) }, "alert id")
                try expect(listed.text.contains(id), "created alert is listed")
                let removed = try await process.callTool("delete_alert", ["id": .string(id)])
                try expect(!removed.isError && removed.text.contains("Deleted alert \(id)"), "\(removed)")
            }
        },
        Check(name: "nativeview-mcp protocol faults: parse error, bad request, unknown method, no reply to notifications") {
            try await withServedProcess { process, _ in
                process.sendRaw("{this is not json")
                let parse = try await process.nextReply()
                try expectEqual(errorCode(parse), -32700)
                try expectEqual(parse["id"], .null)
                process.sendRaw("[1,2,3]")
                try expectEqual(errorCode(try await process.nextReply()), -32600)
                let unknown = try await process.request("resources/list", id: "r-1")
                try expectEqual(errorCode(unknown), -32601)
                try expect(unknown["error"]?["message"]?.stringValue?.contains("resources/list") == true, "\(unknown)")
                let noName = try await process.request("tools/call", ["arguments": [:]], id: 4)
                try expectEqual(errorCode(noName), -32602)
                try process.send(["jsonrpc": "2.0", "method": "notifications/initialized"])
                try process.send(["jsonrpc": "2.0", "method": "notifications/cancelled", "params": ["requestId": 1]])
                try process.send(["jsonrpc": "2.0", "method": "no/such/notification"])
                process.sendRaw("")
                let pong = try await process.request("ping", id: 77)
                try expectEqual(pong["result"], [:])
                try await Task.sleep(for: .milliseconds(300))
                try expectEqual(process.stdoutLines.count, 5)
            }
        },
        Check(name: "nativeview-mcp returns the not-running error when no socket server is listening") {
            let process = try McpProcess(socketPath: shortSocketPath())
            defer { process.kill() }
            let first = try await process.callTool("get_watchlist")
            try expectEqual(first.text, "nativeView is not running. Open the app and try again.")
            try expect(first.isError, "isError on not running")
            let second = try await process.callTool("show_chart", ["symbol": "COINBASE:BTC-USD"], id: 2)
            try expect(second.isError && second.text == ToolSocketClient.notRunningText, "\(second)")
            let list = try await process.request("tools/list", id: 3)
            try expect(list["result"]?["tools"] != nil, "tools/list works without the app")
            let status = await process.finish()
            try expectEqual(status, 0)
            try expect(process.stdoutLines.allSatisfy(isJSONRPCLine), "stdout was pure JSON-RPC")
            try expect(process.stderrText.contains("nativeview-mcp:"), "diagnostics go to stderr")
        },
    ]
}
