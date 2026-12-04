import AgentClient
import Foundation

actor FakeAgent {
    private static let sessionID = "fake-session-1"

    private let scenario: String
    private let inbox: AsyncStream<JSONValue>
    private var responses: [String: JSONValue] = [:]
    private var cancelled = false
    private var mcpSummary = "none"

    init(scenario: String) {
        self.scenario = scenario
        let (inbox, sink) = AsyncStream.makeStream(of: JSONValue.self)
        self.inbox = inbox
        Thread.detachNewThread {
            while let line = readLine() {
                if let message = try? JSONDecoder().decode(JSONValue.self, from: Data(line.utf8)) { sink.yield(message) }
            }
            sink.finish()
        }
    }

    func run() async {
        emit(raw: "fake-agent shell banner, not json")
        for await message in inbox {
            handle(message)
        }
    }

    private func handle(_ message: JSONValue) {
        let id = message["id"]
        guard let method = message["method"]?.stringValue else {
            if let id { responses[id.compactText] = message }
            return
        }
        let params = message["params"] ?? .null
        switch (method, id) {
        case ("initialize", let id?):
            reply(id, [
                "protocolVersion": 1,
                "agentCapabilities": ["promptCapabilities": ["embeddedContext": true]],
                "authMethods": [
                    ["id": "claude-login", "name": "Log in with Claude"],
                    ["id": "subscription", "name": "Claude Subscription"],
                    ["id": "console", "name": "Anthropic Console"],
                ],
                "agentInfo": ["name": "fake-acp-agent", "version": "0.0.1"],
            ])
        case ("session/new", let id?):
            if scenario == "auth" {
                fail(id, code: RPCError.authRequired, message: "Authentication required")
            } else {
                mcpSummary = Self.describeServers(params["mcpServers"])
                reply(id, ["sessionId": .string(Self.sessionID)])
            }
        case ("session/prompt", let id?):
            Task { await self.prompt(id: id, params: params) }
        case ("session/cancel", .none):
            cancelled = true
        case (_, let id?):
            fail(id, code: RPCError.methodNotFound, message: "Method not found")
        default:
            break
        }
    }

    private static func describeServers(_ servers: JSONValue?) -> String {
        guard case .array(let entries)? = servers, !entries.isEmpty else { return "none" }
        return entries.map { entry in
            var variables: [String] = []
            if case .array(let env)? = entry["env"] {
                variables = env.map { "\($0["name"]?.stringValue ?? "")=\($0["value"]?.stringValue ?? "")" }
            }
            return "\(entry["name"]?.stringValue ?? "") \(entry["command"]?.stringValue ?? "") \(variables.joined(separator: ","))"
        }.joined(separator: ";")
    }

    private func prompt(id: JSONValue, params: JSONValue) async {
        switch scenario {
        case "crash": await crash()
        case "slow": await slow(id)
        case "unknown": await unknown(id)
        default: await happy(id, params: params)
        }
    }

    private func happy(_ id: JSONValue, params: JSONValue) async {
        update(["sessionUpdate": "agent_thought_chunk", "content": ["type": "text", "text": "Looking at the chart."]])
        update(["sessionUpdate": "tool_call", "toolCallId": "t1", "title": "Read chart file", "kind": "read", "status": "in_progress"])
        let permission = request(id: "perm-1", method: "session/request_permission", params: [
            "sessionId": .string(Self.sessionID),
            "toolCall": ["toolCallId": "t1", "title": "Read chart file"],
            "options": [
                ["optionId": "allow", "name": "Allow once", "kind": "allow_once"],
                ["optionId": "reject", "name": "Reject", "kind": "reject_once"],
            ],
        ])
        let answer = await response(to: permission, seconds: 10)
        let chosen = answer?["result"]?["outcome"]?["optionId"]?.stringValue ?? "none"
        update(["sessionUpdate": "tool_call_update", "toolCallId": "t1", "status": "completed", "content": [["type": "content", "content": ["type": "text", "text": "read ok"]]]])
        update(["sessionUpdate": "plan", "entries": [
            ["content": "Read the chart", "priority": "high", "status": "completed"],
            ["content": "Summarise", "priority": "medium", "status": "in_progress"],
        ]])
        chunk("Permission chosen: \(chosen).\n")
        var blocks: [JSONValue] = []
        if case .array(let sent)? = params["prompt"] { blocks = sent }
        chunk("Blocks received: \(blocks.count).\n")
        chunk("MCP servers: \(mcpSummary)\n")
        for block in blocks {
            switch block["type"]?.stringValue {
            case "text": chunk("TEXT: \(block["text"]?.stringValue ?? "")\n")
            case "resource": chunk("RESOURCE \(block["resource"]?["uri"]?.stringValue ?? ""): \(block["resource"]?["text"]?.stringValue ?? "")\n")
            case "resource_link": chunk("LINK \(block["uri"]?.stringValue ?? "")\n")
            default: break
            }
        }
        reply(id, ["stopReason": "end_turn"])
    }

    private func crash() async {
        chunk("starting")
        emit(stderr: "fake agent boom: cannot continue")
        try? await Task.sleep(for: .milliseconds(100))
        exit(3)
    }

    private func slow(_ id: JSONValue) async {
        let permission = request(id: 903, method: "session/request_permission", params: [
            "sessionId": .string(Self.sessionID),
            "toolCall": ["toolCallId": "t9", "title": "Slow tool"],
            "options": [["optionId": "allow", "name": "Allow", "kind": "allow_once"]],
        ])
        var tick = 0
        while !cancelled {
            tick += 1
            chunk("tick \(tick) ")
            try? await Task.sleep(for: .milliseconds(40))
        }
        let answer = await response(to: permission, seconds: 5)
        chunk("\npermission outcome: \(answer?["result"]?["outcome"]?["outcome"]?.stringValue ?? "none")")
        reply(id, ["stopReason": "cancelled"])
    }

    private func unknown(_ id: JSONValue) async {
        update(["sessionUpdate": "future_update", "payload": 1])
        update(["sessionUpdate": "usage_update", "used": 10, "size": 100])
        emit(raw: #"{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"fake-session-1","update":{"sessionUpdate":"tool_call","title":5}}}"#)
        emit(raw: #"{ this is not json"#)
        let probe = request(id: 902, method: "x/unknown_request", params: [:])
        let answer = await response(to: probe, seconds: 10)
        let code = answer?["error"]?["code"]?.intValue.map(String.init) ?? "none"
        update(["sessionUpdate": "agent_message_chunk", "content": ["type": "hologram"]])
        chunk(" unknown request answered: \(code). normal reply")
        reply(id, ["stopReason": "end_turn"])
    }

    private func response(to id: JSONValue, seconds: Double) async -> JSONValue? {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if let message = responses[id.compactText] { return message }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return nil
    }

    private func chunk(_ text: String) {
        update(["sessionUpdate": "agent_message_chunk", "content": ["type": "text", "text": .string(text)]])
    }

    private func update(_ body: JSONValue) {
        emit(["jsonrpc": "2.0", "method": "session/update", "params": ["sessionId": .string(Self.sessionID), "update": body]])
    }

    private func request(id: JSONValue, method: String, params: JSONValue) -> JSONValue {
        emit(["jsonrpc": "2.0", "id": id, "method": .string(method), "params": params])
        return id
    }

    private func reply(_ id: JSONValue, _ result: JSONValue) {
        emit(["jsonrpc": "2.0", "id": id, "result": result])
    }

    private func fail(_ id: JSONValue, code: Int, message: String) {
        emit(["jsonrpc": "2.0", "id": id, "error": ["code": .number(Double(code)), "message": .string(message)]])
    }

    private func emit(_ message: JSONValue) {
        emit(raw: message.compactText)
    }

    private func emit(raw line: String) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }

    private func emit(stderr line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }
}
