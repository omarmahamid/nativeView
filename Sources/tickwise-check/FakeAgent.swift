import AgentClient
import Foundation

actor FakeAgent {
    static let defaultSessionID = "fake-session-1"

    let scenario: String
    var sessionID = FakeAgent.defaultSessionID
    var rich = RichState()
    var mcpSummary = "none"
    var cancelled = false
    private let inbox: AsyncStream<JSONValue>
    private var responses: [String: JSONValue] = [:]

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

    var advertisesControls: Bool {
        ["rich", "modes"].contains(scenario)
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
                "agentCapabilities": capabilities,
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
                newSession(id)
            }
        case ("session/prompt", let id?):
            Task { await self.prompt(id: id, params: params) }
        case ("session/cancel", .none):
            cancelled = true
        case (_, let id?) where advertisesControls:
            handleControl(method, id: id, params: params)
        case (_, let id?):
            fail(id, code: RPCError.methodNotFound, message: "Method not found")
        default:
            break
        }
    }

    private var capabilities: JSONValue {
        guard scenario == "rich" else { return ["promptCapabilities": ["embeddedContext": true]] }
        return ["promptCapabilities": ["embeddedContext": true], "loadSession": true, "sessionCapabilities": ["list": [:], "resume": [:]]]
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

    func response(to id: JSONValue, seconds: Double) async -> JSONValue? {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if let message = responses[id.compactText] { return message }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return nil
    }

    func chunk(_ text: String) {
        update(["sessionUpdate": "agent_message_chunk", "content": ["type": "text", "text": .string(text)]])
    }

    func update(_ body: JSONValue) {
        emit(["jsonrpc": "2.0", "method": "session/update", "params": ["sessionId": .string(sessionID), "update": body]])
    }

    func request(id: JSONValue, method: String, params: JSONValue) -> JSONValue {
        emit(["jsonrpc": "2.0", "id": id, "method": .string(method), "params": params])
        return id
    }

    func reply(_ id: JSONValue, _ result: JSONValue) {
        emit(["jsonrpc": "2.0", "id": id, "result": result])
    }

    func fail(_ id: JSONValue, code: Int, message: String) {
        emit(["jsonrpc": "2.0", "id": id, "error": ["code": .number(Double(code)), "message": .string(message)]])
    }

    func emit(_ message: JSONValue) {
        emit(raw: message.compactText)
    }

    func emit(raw line: String) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }

    func emit(stderr line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }
}
