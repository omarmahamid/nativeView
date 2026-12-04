import AgentClient
import Foundation

extension FakeAgent {
    func prompt(id: JSONValue, params: JSONValue) async {
        switch scenario {
        case "crash": await crash()
        case "slow": await slow(id)
        case "unknown": await unknown(id)
        case "rich", "modes": await richPrompt(id, params: params)
        case "echo": echo(id, params: params)
        case "minimal": minimal(id)
        default: await happy(id, params: params)
        }
    }

    private func happy(_ id: JSONValue, params: JSONValue) async {
        update(["sessionUpdate": "agent_thought_chunk", "content": ["type": "text", "text": "Looking at the chart."]])
        update(["sessionUpdate": "tool_call", "toolCallId": "t1", "title": "Read chart file", "kind": "read", "status": "in_progress"])
        let permission = request(id: "perm-1", method: "session/request_permission", params: [
            "sessionId": .string(sessionID),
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

    private func echo(_ id: JSONValue, params: JSONValue) {
        chunk("BLOCKS " + (params["prompt"]?.compactText ?? "[]"))
        reply(id, ["stopReason": "end_turn"])
    }

    private func minimal(_ id: JSONValue) {
        chunk("ok")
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
            "sessionId": .string(sessionID),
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
}
