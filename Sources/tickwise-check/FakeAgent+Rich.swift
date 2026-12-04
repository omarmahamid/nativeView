import AgentClient
import Foundation

struct RichState {
    var model = "default"
    var effort = "medium"
    var mode = "default"
    var fast = false
    var turns = 0
}

extension FakeAgent {
    static let bashCommand = "cd /Users/example/agent-workspace && awk -F, 'NR>1 {print $1, $5}' charts/US_AAPL_1d.csv | tail -3"
    static let bashDescription = "Summarize AAPL daily open, high, low, close from the chart file"

    private var effortLevels: [String] {
        rich.model == "fable" ? ["low", "medium", "high"] : ["low", "medium", "high", "max"]
    }

    var configOptions: JSONValue {
        let efforts: [JSONValue] = effortLevels.map { ["value": .string($0), "name": .string($0.capitalized)] }
        return [
            ["id": "model", "name": "Model", "category": "model", "type": "select", "currentValue": .string(rich.model), "options": [
                ["value": "default", "name": "Default", "description": "Opus"],
                ["value": "opus", "name": "Opus"],
                ["value": "fable", "name": "Fable"],
                ["value": "broken", "name": "Broken"],
            ]],
            ["id": "effort", "name": "Effort", "category": "thought_level", "type": "select", "currentValue": .string(rich.effort), "options": .array(efforts)],
            ["id": "fast_mode", "name": "Fast mode", "type": "boolean", "currentValue": .bool(rich.fast)],
            ["id": "widget", "name": "Widget", "type": "slider", "currentValue": 3],
            ["name": "option without an id", "type": "select"],
            ["id": "mode", "name": "Mode", "category": "mode", "type": "select", "currentValue": .string(rich.mode), "options": modeChoices],
            ["id": "agent", "name": "Agent", "type": "select", "currentValue": "default", "options": [
                ["group": "built-in", "name": "Built-in", "options": [["value": "default", "name": "Default"]]],
                ["group": "custom", "name": "Custom", "options": [["value": "reviewer", "name": "Reviewer"]]],
            ]],
        ]
    }

    private var modeChoices: JSONValue {
        [
            ["value": "default", "name": "Default"],
            ["value": "acceptEdits", "name": "Accept Edits"],
            ["value": "plan", "name": "Plan"],
            ["value": "bypassPermissions", "name": "Bypass"],
        ]
    }

    var modes: JSONValue {
        ["currentModeId": .string(rich.mode), "availableModes": [
            ["id": "default", "name": "Default"],
            ["id": "acceptEdits", "name": "Accept Edits"],
            ["id": "plan", "name": "Plan"],
        ]]
    }

    func newSession(_ id: JSONValue) {
        sessionID = FakeAgent.defaultSessionID
        switch scenario {
        case "rich":
            reply(id, ["sessionId": .string(sessionID), "modes": modes, "configOptions": configOptions])
            announce()
        case "modes":
            reply(id, ["sessionId": .string(sessionID), "modes": modes])
        default:
            reply(id, ["sessionId": .string(sessionID)])
        }
    }

    private func announce() {
        update(["sessionUpdate": "available_commands_update", "availableCommands": [
            ["name": "compact", "description": "Summarize the conversation", "input": ["hint": "what to keep"]],
            ["name": "review", "description": "Review recent changes", "input": .null],
            ["name": "context", "description": "Show context usage"],
        ]])
        update(["sessionUpdate": "session_info_update", "title": "Fake chart chat"])
        update(["sessionUpdate": "usage_update", "used": 1200, "size": 200_000, "cost": ["amount": .number(0.0123), "currency": "USD"]])
    }

    func handleControl(_ method: String, id: JSONValue, params: JSONValue) {
        switch method {
        case "session/set_config_option" where scenario == "rich": setConfig(id, params)
        case "session/set_mode": setMode(id, params)
        case "session/list" where scenario == "rich": listSessions(id, params)
        case "session/load" where scenario == "rich": reopen(id, params, replay: true)
        case "session/resume" where scenario == "rich": reopen(id, params, replay: false)
        default: fail(id, code: RPCError.methodNotFound, message: "Method not found")
        }
    }

    private func setMode(_ id: JSONValue, _ params: JSONValue) {
        guard let mode = params["modeId"]?.stringValue, ["default", "acceptEdits", "plan"].contains(mode) else {
            fail(id, code: RPCError.invalidParams, message: "Invalid mode")
            return
        }
        rich.mode = mode
        reply(id, [:])
        update(["sessionUpdate": "current_mode_update", "currentModeId": .string(mode)])
    }

    private func setConfig(_ id: JSONValue, _ params: JSONValue) {
        guard let configId = params["configId"]?.stringValue, let value = params["value"] else {
            fail(id, code: RPCError.invalidParams, message: "Missing configId or value")
            return
        }
        switch (configId, value) {
        case ("model", .string(let model)) where ["default", "opus", "fable"].contains(model):
            rich.model = model
            if !effortLevels.contains(rich.effort) { rich.effort = "high" }
        case ("model", .string("broken")):
            fail(id, code: -32603, message: "Model unavailable")
            return
        case ("effort", .string(let level)) where effortLevels.contains(level):
            rich.effort = level
        case ("mode", .string(let mode)) where ["default", "acceptEdits", "plan", "bypassPermissions"].contains(mode):
            rich.mode = mode
            update(["sessionUpdate": "current_mode_update", "currentModeId": .string(mode)])
        case ("fast_mode", .bool(let on)):
            rich.fast = on
        default:
            fail(id, code: RPCError.invalidParams, message: "Invalid value for config option \(configId): \(value.compactText)")
            return
        }
        update(["sessionUpdate": "config_option_update", "configOptions": configOptions])
        reply(id, ["configOptions": configOptions])
    }

    private func listSessions(_ id: JSONValue, _ params: JSONValue) {
        let cwd = params["cwd"] ?? "/unknown"
        reply(id, ["sessions": [
            ["sessionId": "hist-1", "cwd": cwd, "title": "Review AAPL", "updatedAt": "2026-12-03T10:00:00.000Z"],
            ["sessionId": "hist-2", "cwd": cwd, "title": .null, "updatedAt": "2026-12-01T09:30:00.000Z"],
            ["cwd": cwd, "title": "malformed, no session id"],
        ]])
    }

    private func reopen(_ id: JSONValue, _ params: JSONValue, replay: Bool) {
        guard let target = params["sessionId"]?.stringValue, ["hist-1", "hist-2"].contains(target) else {
            fail(id, code: -32002, message: "Resource not found: \(params["sessionId"]?.stringValue ?? "")")
            return
        }
        sessionID = target
        if replay {
            update(["sessionUpdate": "user_message_chunk", "content": ["type": "text", "text": .string("Earlier question in \(target)")]])
            update(["sessionUpdate": "agent_message_chunk", "content": ["type": "text", "text": .string("Earlier answer in \(target).")]])
            update(["sessionUpdate": "tool_call", "toolCallId": "h1", "title": "Read charts/US_AAPL_1d.csv", "kind": "read", "status": "completed"])
        }
        reply(id, ["modes": modes, "configOptions": configOptions])
        announce()
    }

    func richPrompt(_ id: JSONValue, params: JSONValue) async {
        var text = ""
        if case .array(let blocks)? = params["prompt"] {
            text = blocks.compactMap { $0["text"]?.stringValue }.first ?? ""
        }
        rich.turns += 1
        try? await Task.sleep(for: .milliseconds(250))
        if text.contains("tool") { runBash() }
        chunk("reply to: \(text)")
        update(["sessionUpdate": "usage_update", "used": .number(Double(1200 * (rich.turns + 1))), "size": 200_000])
        reply(id, ["stopReason": "end_turn"])
    }

    private func runBash() {
        let input: JSONValue = ["description": .string(Self.bashDescription), "command": .string(Self.bashCommand)]
        update(["sessionUpdate": "tool_call", "toolCallId": "b1", "name": "Bash", "title": .string(Self.bashCommand), "kind": "execute", "status": "pending", "rawInput": input,
                "content": [["type": "content", "content": ["type": "text", "text": .string(Self.bashDescription)]]]])
        update(["sessionUpdate": "tool_call_update", "toolCallId": "b1", "status": "completed",
                "content": [["type": "content", "content": ["type": "text", "text": "```console\n2026-12-01 347.1\n2026-12-02 348.4\n```"]]]])
    }
}
