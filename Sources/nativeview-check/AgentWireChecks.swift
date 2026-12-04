import AgentClient
import Foundation

enum AgentWireChecks {
    static func decode<Value: Decodable>(_ text: String, as type: Value.Type = Value.self) throws -> Value {
        try JSONDecoder().decode(Value.self, from: Data(text.utf8))
    }

    static func update(_ text: String) throws -> SessionUpdate {
        try decode(text)
    }

    static let all: [Check] = [
        Check(name: "JSONValue round trips every shape and encodes on one line") {
            let source = #"{"a":[1,2.5,-3,true,false,null,"x\ny"],"b":{"c":"\u00e9","d":[]},"e":1e20}"#
            let value: JSONValue = try decode(source)
            let again: JSONValue = try decode(value.compactText)
            try expectEqual(value, again)
            try expect(!value.compactText.contains("\n"), "single line")
            try expectEqual(value["b"]?["c"], JSONValue.string("é"))
            try expectEqual(JSONValue.number(7).compactText, "7")
            try expectEqual(JSONValue.number(7).intValue, 7)
            try expectEqual(JSONValue.number(7.5).intValue, nil)
        },
        Check(name: "Inbound messages classify by shape and bad ones are dropped") {
            guard case .request(let id, let method, _)? = InboundMessage.parse(#"{"jsonrpc":"2.0","id":"perm-1","method":"session/request_permission","params":{}}"#) else {
                throw CheckFailure(description: "string id request")
            }
            try expectEqual(id, RequestID.string("perm-1"))
            try expectEqual(method, "session/request_permission")
            guard case .notification("session/update", _)? = InboundMessage.parse(#"{"jsonrpc":"2.0","method":"session/update","params":{}}"#) else {
                throw CheckFailure(description: "notification")
            }
            guard case .response(.int(4), let result)? = InboundMessage.parse(#"{"jsonrpc":"2.0","id":4,"result":{"ok":true}}"#) else {
                throw CheckFailure(description: "response")
            }
            try expectEqual(result["ok"], JSONValue.bool(true))
            guard case .failure(.int(5), let error)? = InboundMessage.parse(#"{"jsonrpc":"2.0","id":5,"error":{"code":-32000,"message":"Authentication required"}}"#) else {
                throw CheckFailure(description: "error response")
            }
            try expectEqual(error.code, RPCError.authRequired)
            try expect(InboundMessage.parse(#"{"jsonrpc":"2.0"}"#) == nil, "no id and no method is dropped")
            try expect(InboundMessage.parse("{ nope") == nil, "invalid json is dropped")
        },
        Check(name: "Session updates decode leniently including unknown kinds") {
            guard case .agentMessage(.text("hi")) = try update(#"{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"hi"}}"#) else {
                throw CheckFailure(description: "agent chunk")
            }
            guard case .usage(let usage) = try update(#"{"sessionUpdate":"usage_update","used":1,"size":2}"#) else {
                throw CheckFailure(description: "usage_update")
            }
            try expectEqual(usage, ContextUsage(used: 1, size: 2))
            guard case .unknown("brand_new") = try update(#"{"sessionUpdate":"brand_new"}"#) else {
                throw CheckFailure(description: "unknown kind")
            }
            guard case .agentMessage(.unknown("hologram")) = try update(#"{"sessionUpdate":"agent_message_chunk","content":{"type":"hologram"}}"#) else {
                throw CheckFailure(description: "unknown content")
            }
            guard case .notice(.warning, "heads up") = try update(#"{"sessionUpdate":"notice","severity":"warning","title":"heads up"}"#) else {
                throw CheckFailure(description: "notice")
            }
            guard case .plan(let entries) = try update(#"{"sessionUpdate":"plan","entries":[{"content":"a","priority":"high","status":"in_progress"},{"content":"b","priority":"urgent","status":"someday"}]}"#) else {
                throw CheckFailure(description: "plan")
            }
            try expectEqual(entries.map(\.status), [.inProgress, .unknown])
            try expectEqual(entries.map(\.priority), [.high, .unknown])
        },
        Check(name: "Tool calls decode leniently and malformed ones throw") {
            guard case .toolCall(let call) = try update(#"{"sessionUpdate":"tool_call","toolCallId":"t1","title":"Run","kind":"teleport","status":"melting","content":[{"type":"content","content":{"type":"text","text":"out"}},{"type":"diff","path":"a.txt","newText":"n"},{"type":"terminal","terminalId":"x"},{"type":"mystery"}],"rawInput":{"command":"ls"}}"#) else {
                throw CheckFailure(description: "tool_call")
            }
            try expectEqual(call.kind, ToolKind.other)
            try expectEqual(call.status, ToolCallStatus.unknown)
            try expectEqual(call.content.count, 4)
            try expectEqual(call.rawInput?["command"], JSONValue.string("ls"))
            guard case .toolCallUpdate(let patch) = try update(#"{"sessionUpdate":"tool_call_update","toolCallId":"t1","status":"completed"}"#) else {
                throw CheckFailure(description: "tool_call_update")
            }
            try expectEqual(patch.status, ToolCallStatus.completed)
            try expect(patch.title == nil && patch.content == nil, "untouched fields stay nil")
            do {
                _ = try update(#"{"sessionUpdate":"tool_call","title":5}"#)
                throw CheckFailure(description: "malformed tool_call should throw")
            } catch is DecodingError {}
        },
        Check(name: "Content blocks, handshake results and permission requests decode and encode") {
            let blocks: [ContentBlock] = [
                .text("a"),
                .resourceLink(ResourceLink(name: "f.csv", uri: "file:///f.csv", mimeType: "text/csv")),
                .resource(ResourceContents(uri: "x://y", text: "body", mimeType: "text/plain")),
            ]
            let encoded = try JSONEncoder().encode(blocks)
            try expectEqual(try JSONDecoder().decode([ContentBlock].self, from: encoded), blocks)
            let json: JSONValue = try decode(String(decoding: encoded, as: UTF8.self))
            guard case .array(let items) = json else { throw CheckFailure(description: "array") }
            try expectEqual(items.compactMap { $0["type"]?.stringValue }, ["text", "resource_link", "resource"])
            let hello: InitializeResult = try decode(#"{"protocolVersion":1,"agentCapabilities":{"promptCapabilities":{"embeddedContext":true},"loadSession":true},"authMethods":[{"id":"a","name":"Log in with Claude"},{"id":"b"}],"agentInfo":{"name":"adapter","version":"9"}}"#)
            try expectEqual(hello.agentCapabilities, AgentCapabilities(embeddedContext: true, loadSession: true))
            try expectEqual(hello.authMethods.map(\.name), ["Log in with Claude", "b"])
            try expectEqual(hello.agentInfo?.version, "9")
            let bare: InitializeResult = try decode(#"{"protocolVersion":1,"agentInfo":"nonsense"}"#)
            try expectEqual(bare.agentCapabilities, AgentCapabilities.none)
            try expect(bare.agentInfo == nil && bare.authMethods.isEmpty, "bad optional fields fall back")
            let stop: PromptResult = try decode(#"{"stopReason":"warp_drive"}"#)
            try expectEqual(stop.stopReason, StopReason.unknown)
            let permission: PermissionRequest = try decode(#"{"sessionId":"s","toolCall":{"toolCallId":"t","title":"Edit file","kind":"edit"},"options":[{"optionId":"1","name":"Yes","kind":"allow_always"},{"optionId":"2","name":"No","kind":"reject_once"},{"optionId":"3","name":"Hm","kind":"shrug"}]}"#)
            try expectEqual(permission.options.map(\.kind), [.allowAlways, .rejectOnce, .other])
            try expectEqual(permission.toolCall.title, "Edit file")
        },
        Check(name: "Transcript merges message and thought chunks into the open item") {
            var transcript = Transcript()
            transcript.appendUser("question")
            for update in [
                SessionUpdate.agentThought(.text("think ")),
                .agentThought(.text("hard")),
                .agentMessage(.text("Hel")),
                .agentMessage(.text("lo")),
                .agentThought(.text("again")),
                .agentMessage(.text("Bye")),
            ] {
                transcript.apply(update)
            }
            try expectEqual(transcript.items.map(\.kind), [
                .user("question"), .thought("think hard"), .agent("Hello"), .thought("again"), .agent("Bye"),
            ])
            try expectEqual(Set(transcript.items.map(\.id)).count, 5)
        },
        Check(name: "Transcript patches a tool call by id and keeps untouched fields") {
            var transcript = Transcript()
            for text in [
                #"{"sessionUpdate":"tool_call","toolCallId":"a","title":"Run ls","kind":"execute","status":"in_progress","rawInput":{"c":1}}"#,
                #"{"sessionUpdate":"tool_call","toolCallId":"b","title":"Other","status":"pending"}"#,
                #"{"sessionUpdate":"tool_call_update","toolCallId":"a","status":"completed","content":[{"type":"content","content":{"type":"text","text":"file1\nfile2"}}]}"#,
                #"{"sessionUpdate":"tool_call_update","toolCallId":"zz","title":"Late arrival"}"#,
            ] {
                transcript.apply(try update(text))
            }
            try expectEqual(transcript.items.count, 3)
            guard case .tool(let first) = transcript.items[0].kind, case .tool(let second) = transcript.items[1].kind, case .tool(let late) = transcript.items[2].kind else {
                throw CheckFailure(description: "three tool items expected")
            }
            try expectEqual(first.status, ToolCallStatus.completed)
            try expectEqual(first.title, "Run ls")
            try expectEqual(first.kind, ToolKind.execute)
            try expectEqual(first.detail, "file1\nfile2")
            try expectEqual(first.input?["c"], JSONValue.number(1))
            try expectEqual(second.status, ToolCallStatus.pending)
            try expectEqual(late.title, "Late arrival")
        },
        Check(name: "Transcript replaces the plan within a turn and starts a new one next turn") {
            var transcript = Transcript()
            transcript.appendUser("one")
            transcript.apply(.plan([PlanEntry(content: "a")]))
            transcript.apply(.agentMessage(.text("working")))
            transcript.apply(.plan([PlanEntry(content: "a", status: .completed), PlanEntry(content: "b")]))
            try expectEqual(transcript.items.count, 3)
            try expectEqual(transcript.items[1].kind, .plan([PlanEntry(content: "a", status: .completed), PlanEntry(content: "b")]))
            transcript.appendUser("two")
            transcript.apply(.plan([PlanEntry(content: "c")]))
            try expectEqual(transcript.items.count, 5)
            try expectEqual(transcript.items[1].kind, .plan([PlanEntry(content: "a", status: .completed), PlanEntry(content: "b")]))
            transcript.apply(.unknown("usage_update"))
            transcript.apply(.userMessage(.text("echo")))
            try expectEqual(transcript.items.count, 5)
        },
    ]
}
