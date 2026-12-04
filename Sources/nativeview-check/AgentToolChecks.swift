import AgentClient
import Foundation

enum AgentToolChecks {
    static let bashCall = #"{"sessionUpdate":"tool_call","toolCallId":"b1","name":"Bash","title":"cd /Users/example/agent-workspace && awk -F, 'NR>1 {print $1, $5}' charts/US_AAPL_1d.csv | tail -3","kind":"execute","status":"pending","rawInput":{"description":"Summarize AAPL daily open, high, low, close from the chart file","command":"cd /Users/example/agent-workspace && awk -F, 'NR>1 {print $1, $5}' charts/US_AAPL_1d.csv | tail -3"},"content":[{"type":"content","content":{"type":"text","text":"Summarize AAPL daily open, high, low, close from the chart file"}}]}"#
    static let bashDone = #"{"sessionUpdate":"tool_call_update","toolCallId":"b1","status":"completed","content":[{"type":"content","content":{"type":"text","text":"```console\n2026-12-01 347.1\n2026-12-02 348.4\n```"}}]}"#

    static func item(_ updates: String...) throws -> ToolCallItem {
        var transcript = Transcript()
        for text in updates { transcript.apply(try AgentWireChecks.update(text)) }
        guard case .tool(let item)? = transcript.items.first?.kind else { throw CheckFailure(description: "tool item") }
        return item
    }

    static let all: [Check] = [
        Check(name: "Tool row prefers the input description, names the kind and strips the console fence from the exact Bash payload") {
            let running = try item(bashCall)
            try expectEqual(running.summary, ToolSummary(word: "Bash", detail: "Summarize AAPL daily open, high, low, close from the chart file"))
            try expectEqual(running.output, "")
            let done = try item(bashCall, bashDone)
            try expectEqual(done.status, ToolCallStatus.completed)
            try expectEqual(done.output, "2026-12-01 347.1\n2026-12-02 348.4")
            try expect(!done.output.contains("```"), "no backticks reach the screen")
            try expectEqual(done.summary.detail, "Summarize AAPL daily open, high, low, close from the chart file")
        },
        Check(name: "Tool row falls back to the title, trims the repeated kind word and keeps one line") {
            let read = try item(#"{"sessionUpdate":"tool_call","toolCallId":"r","title":"Read charts/US_AAPL_1d.csv (1 - 30)","kind":"read","status":"in_progress"}"#)
            try expectEqual(read.summary, ToolSummary(word: "Read", detail: "charts/US_AAPL_1d.csv (1 - 30)"))
            let multi = try item(#"{"sessionUpdate":"tool_call","toolCallId":"m","title":"echo one\necho two","kind":"execute","rawInput":{"command":"echo one\necho two"}}"#)
            try expectEqual(multi.summary.detail, "echo one echo two")
            let search = try item(#"{"sessionUpdate":"tool_call","toolCallId":"s","title":"Search \"AAPL earnings\"","kind":"search"}"#)
            try expectEqual(search.summary, ToolSummary(word: "Search", detail: "\"AAPL earnings\""))
            let unnamed = try item(#"{"sessionUpdate":"tool_call","toolCallId":"u","title":"Do something","kind":"teleport"}"#)
            try expectEqual(unnamed.summary, ToolSummary(word: "Tool", detail: "Do something"))
            let blankDescription = try item(#"{"sessionUpdate":"tool_call","toolCallId":"d","title":"Fetch https://x.test","kind":"fetch","rawInput":{"description":"  "}}"#)
            try expectEqual(blankDescription.summary, ToolSummary(word: "Fetch", detail: "https://x.test"))
        },
        Check(name: "MCP tool rows show the tool name and its arguments") {
            let mcp = try item(#"{"sessionUpdate":"tool_call","toolCallId":"c","name":"mcp__nativeview__get_bars","title":"nativeview get_bars","kind":"other","rawInput":{"symbol":"US:AAPL","interval":"1d","limit":30}}"#)
            try expectEqual(mcp.summary, ToolSummary(word: "get_bars", detail: "interval 1d, limit 30, symbol US:AAPL"))
            let viaMeta = try item(#"{"sessionUpdate":"tool_call","toolCallId":"c2","_meta":{"claudeCode":{"toolName":"mcp__nativeview__get_quote"}},"title":"get_quote","kind":"other"}"#)
            try expectEqual(viaMeta.summary, ToolSummary(word: "get_quote", detail: "get_quote"))
            let patched = try item(#"{"sessionUpdate":"tool_call","toolCallId":"c3","title":"x","kind":"other"}"#, #"{"sessionUpdate":"tool_call_update","toolCallId":"c3","name":"Task","title":"Explore the repo"}"#)
            try expectEqual(patched.summary, ToolSummary(word: "Task", detail: "Explore the repo"))
        },
        Check(name: "Expanded tool input becomes labelled fields with the command first and in code") {
            let call = try item(bashCall)
            try expectEqual(call.inputFields.map(\.label), ["command", "description"])
            try expectEqual(call.inputFields.map(\.isCode), [true, false])
            try expectEqual(call.inputFields[1].value, "Summarize AAPL daily open, high, low, close from the chart file")
            let nested = try item(#"{"sessionUpdate":"tool_call","toolCallId":"n","title":"t","rawInput":{"limit":30,"flag":true,"none":null,"list":[1,2],"path":"a b"}}"#)
            try expectEqual(nested.inputFields.map { "\($0.label)=\($0.value)" }, ["flag=true", "limit=30", "list=[1,2]", "none=null", "path=a b"])
            let scalar = try item(#"{"sessionUpdate":"tool_call","toolCallId":"p","title":"t","rawInput":"raw text"}"#)
            try expectEqual(scalar.inputFields, [ToolField(label: "input", value: "raw text", isCode: true)])
            try expect(try item(#"{"sessionUpdate":"tool_call","toolCallId":"q","title":"t"}"#).inputFields.isEmpty, "no input, no fields")
        },
        Check(name: "Fence stripping only removes a wrapping fence") {
            try expectEqual(ToolOutput.stripFence("```console\nline 1\nline 2\n```"), "line 1\nline 2")
            try expectEqual(ToolOutput.stripFence("```\nplain\n```\n"), "plain")
            try expectEqual(ToolOutput.stripFence("```console\n```"), "")
            try expectEqual(ToolOutput.stripFence("no fence\nat all"), "no fence\nat all")
            try expectEqual(ToolOutput.stripFence("```swift\nlet x = 1"), "```swift\nlet x = 1")
            try expectEqual(ToolOutput.stripFence("text\n```\ncode\n```"), "text\n```\ncode\n```")
            try expectEqual(ToolOutput.stripFence("```a```b\nx\n```"), "```a```b\nx\n```")
        },
    ]
}
