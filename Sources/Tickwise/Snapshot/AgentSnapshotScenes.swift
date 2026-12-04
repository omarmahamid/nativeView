import AgentClient
import SwiftUI

struct AgentScene {
    let name: String
    let size: CGSize
    let header: HeaderModel
    let items: [TranscriptItem]
    var queue: [String] = []
    var permission: PermissionPrompt?
    var running = false
    var expandedTools: Set<String> = []
    var draft = ""
    var slash: [SlashEntry] = []
    let status: StatusLineModel
    var tabs: TabStripModel?
}

enum AgentSnapshotScenes {
    static let size = CGSize(width: 460, height: 560)

    static let bashCall = #"{"sessionUpdate":"tool_call","toolCallId":"b1","name":"Bash","title":"cd /Users/example/agent-workspace && awk -F, 'NR>1 {print $1, $5}' charts/US_AAPL_1d.csv | tail -14","kind":"execute","status":"pending","rawInput":{"description":"Summarize AAPL daily open, high, low, close from the chart file","command":"cd /Users/example/agent-workspace && awk -F, 'NR>1 {print $1, $5}' charts/US_AAPL_1d.csv | tail -14"}}"#

    static var bashOutput: String {
        let rows = (0..<14).map { "2026-11-\(String(format: "%02d", $0 + 10)) \(String(format: "%.2f", 331.4 + Double($0) * 1.17))" }
        return "```console\n" + rows.joined(separator: "\n") + "\n```"
    }

    static func all() -> [AgentScene] {
        [casual(), tools(), permission(), slash(), statusLine(), minimal(), tabs()]
    }

    private static func casual() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("whats up ?")
            transcript.apply(AgentSnapshotFixtures.chunk("Hey! Not much, I'm good. What do you want to look at today?"))
        }
        return AgentScene(name: "claude-casual", size: size, header: AgentSnapshotFixtures.header(title: "whats up ?", status: "Ready", tint: Theme.up, sessions: true), items: items, status: AgentSnapshotFixtures.statusLine(facts))
    }

    private static func tools() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("How did AAPL do over the last two weeks?", attachment: "AAPL · 5m · 156 bars")
            transcript.apply(.agentThought(.text("The user wants a two week view, daily bars are enough.")))
            AgentSnapshotFixtures.apply([
                #"{"sessionUpdate":"tool_call","toolCallId":"r1","name":"Read","title":"Read charts/US_AAPL_1d.csv (1 - 30)","kind":"read","status":"pending"}"#,
                #"{"sessionUpdate":"tool_call_update","toolCallId":"r1","status":"completed"}"#,
                #"{"sessionUpdate":"tool_call","toolCallId":"m1","name":"mcp__tickwise__get_bars","title":"tickwise get_bars","kind":"other","status":"pending","rawInput":{"symbol":"US:AAPL","interval":"1d","limit":14}}"#,
                #"{"sessionUpdate":"tool_call_update","toolCallId":"m1","status":"completed"}"#,
                bashCall,
                #"{"sessionUpdate":"tool_call_update","toolCallId":"b1","status":"completed","content":[{"type":"content","content":{"type":"text","text":"\#(bashOutput.replacingOccurrences(of: "\n", with: "\\n"))"}}]}"#,
                #"{"sessionUpdate":"tool_call","toolCallId":"s1","name":"Grep","title":"Search \"earnings\" in notes","kind":"search","status":"failed"}"#,
                #"{"sessionUpdate":"tool_call","toolCallId":"f1","name":"WebFetch","title":"Fetch https://example.com/aapl","kind":"fetch","status":"in_progress"}"#,
            ], to: &transcript)
        }
        return AgentScene(
            name: "claude-tools", size: CGSize(width: 460, height: 640),
            header: AgentSnapshotFixtures.header(title: "How did AAPL do over the last two weeks?", status: "Working", tint: .blue, sessions: true),
            items: items, queue: ["and compare it with SPY"], running: true, expandedTools: ["b1"], status: AgentSnapshotFixtures.statusLine(facts)
        )
    }

    private static func permission() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("Clean up the old chart exports in the workspace")
            AgentSnapshotFixtures.apply([
                #"{"sessionUpdate":"tool_call","toolCallId":"d1","name":"Bash","title":"rm charts/COINBASE_BTC-USD_5m.csv","kind":"execute","status":"pending","rawInput":{"description":"Delete the stale BTC export","command":"rm charts/COINBASE_BTC-USD_5m.csv"}}"#,
            ], to: &transcript)
        }
        let prompt = AgentSnapshotFixtures.decode(#"{"sessionId":"s","toolCall":{"toolCallId":"d1","title":"rm charts/COINBASE_BTC-USD_5m.csv","kind":"execute","rawInput":{"description":"Delete the stale BTC export","command":"rm charts/COINBASE_BTC-USD_5m.csv"}},"options":[{"optionId":"allow","name":"Yes","kind":"allow_once"},{"optionId":"always","name":"Yes, always","kind":"allow_always"},{"optionId":"reject","name":"No","kind":"reject_once"}]}"#, as: PermissionRequest.self)
        let pending = prompt.map { PermissionPrompt(id: .string("p1"), toolCallId: $0.toolCall.toolCallId, title: $0.toolCall.title ?? "Tool call", kind: $0.toolCall.kind, input: $0.toolCall.rawInput, options: $0.options) }
        return AgentScene(name: "claude-permission", size: CGSize(width: 460, height: 400), header: AgentSnapshotFixtures.header(title: "Clean up the old chart exports in the workspace", status: "Working", tint: .blue, sessions: true), items: items, permission: pending, running: true, status: AgentSnapshotFixtures.statusLine(facts))
    }

    private static func slash() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("whats up ?")
            transcript.apply(AgentSnapshotFixtures.chunk("Hey! What do you want to look at today?"))
        }
        let draft = "/c"
        return AgentScene(name: "claude-slash-menu", size: CGSize(width: 460, height: 420), header: AgentSnapshotFixtures.header(title: "whats up ?", status: "Ready", tint: Theme.up, sessions: true), items: items, draft: draft, slash: SlashMenu.entries(for: draft, commands: facts.commands), status: AgentSnapshotFixtures.statusLine(facts))
    }

    private static func statusLine() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        return AgentScene(name: "claude-status-line", size: CGSize(width: 460, height: 150), header: AgentSnapshotFixtures.header(title: "Claude", status: "Ready", tint: Theme.up, sessions: true), items: [], draft: "Compare AAPL with SPY", status: AgentSnapshotFixtures.statusLine(facts, attach: true))
    }

    private static func tabs() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: true)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("Compare AAPL with SPY over the last month")
            transcript.apply(AgentSnapshotFixtures.chunk("AAPL gained 4.1% against 2.3% for SPY, with a sharper pullback in the second week."))
        }
        let titles = ["Compare AAPL with SPY over the last month", "BTC weekly levels", "New session"]
        let entries = titles.map { TabStripItem(id: UUID(), title: $0) }
        return AgentScene(
            name: "claude-tabs", size: CGSize(width: 520, height: 260),
            header: AgentSnapshotFixtures.header(title: titles[0], status: "Ready", tint: Theme.up, sessions: true),
            items: items, status: AgentSnapshotFixtures.statusLine(facts),
            tabs: TabStripModel(items: entries, selected: entries[0].id)
        )
    }

    private static func minimal() -> AgentScene {
        let facts = AgentSnapshotFixtures.facts(controls: false)
        let items = AgentSnapshotFixtures.transcript { transcript in
            transcript.appendUser("whats up ?")
            transcript.apply(AgentSnapshotFixtures.chunk("Hey! What do you want to look at today?"))
        }
        return AgentScene(name: "claude-minimal-agent", size: CGSize(width: 460, height: 300), header: AgentSnapshotFixtures.header(title: "whats up ?", status: "Ready", tint: Theme.up, sessions: false), items: items, status: AgentSnapshotFixtures.statusLine(facts))
    }
}
