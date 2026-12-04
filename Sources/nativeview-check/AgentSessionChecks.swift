import AgentClient
import Darwin
import Foundation
import MarketCore

enum AgentSessionChecks {
    static var executable: String {
        Bundle.main.executablePath ?? CommandLine.arguments[0]
    }

    static func command(_ scenario: String) -> String {
        "'\(executable)' --fake-acp-agent \(scenario)"
    }

    static func launch(_ scenario: String, workspace: URL, remembered: RememberedChoices = RememberedChoices(), resume: String? = nil) async -> AgentSession {
        let session = await AgentSession()
        await session.start(command: command(scenario), workspace: workspace, mcpServers: [], remembered: remembered, resume: resume)
        return session
    }

    static func isGone(_ pid: Int32) async -> Bool {
        await waitUntil(seconds: 8) { kill(pid, 0) != 0 && errno == ESRCH }
    }

    static func phase(_ session: AgentSession, within seconds: TimeInterval = 40, where matches: @escaping @Sendable (AgentPhase) -> Bool) async -> Bool {
        await waitUntil(seconds: seconds) { matches(await session.phase) }
    }

    static func kinds(_ session: AgentSession) async -> [String] {
        await session.transcript.items.map { item in
            switch item.kind {
            case .user: "user"
            case .attachment: "attachment"
            case .agent: "agent"
            case .thought: "thought"
            case .tool: "tool"
            case .plan: "plan"
            case .notice: "notice"
            }
        }
    }

    static func agentText(_ session: AgentSession) async -> String {
        await session.transcript.items.compactMap { item in
            if case .agent(let text) = item.kind { return text }
            return nil
        }.joined(separator: "\n")
    }

    static func notices(_ session: AgentSession) async -> [String] {
        await session.transcript.items.compactMap { item in
            if case .notice(_, let text) = item.kind { return text }
            return nil
        }
    }

    static func chartPrompt(embedded: Bool) -> (blocks: [ContentBlock], summary: String, attachment: PromptAttachment) {
        let summary = ChartExport.summary(symbol: StateChecks.btc, interval: .m5, series: ExportChecks.series(), quote: ExportChecks.quote, csvPath: "/tmp/charts/COINBASE_BTC-USD_5m.csv")
        let attachment = PromptAttachment(name: "COINBASE_BTC-USD_5m.csv", summary: summary, fileURL: URL(fileURLWithPath: "/tmp/charts/COINBASE_BTC-USD_5m.csv"))
        return (AgentPrompt.blocks(text: "Analyze this chart", attachment: attachment, embeddedContext: embedded), summary, attachment)
    }

    static let all: [Check] = [
        Check(name: "fake agent happy path: login shell, junk skipped, permission card, chart reaches the agent") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("happy", workspace: workspace)
            let ready = await phase(session) { $0 == .ready }
            try confirm(ready, "ready, got \(await session.phase), stderr \(await session.stderrTail)")
            let pid = try require(await session.processID, "pid while running")
            try expectEqual(await session.agentInfo?.name, "fake-acp-agent")
            try confirm(await session.supportsEmbeddedContext, "embedded context advertised")
            let prompt = chartPrompt(embedded: await session.supportsEmbeddedContext)
            await session.send(prompt.blocks, display: "Analyze this chart")
            try expectEqual(await session.phase, .running)
            let asked = await waitUntil(seconds: 20) { await session.pendingPermission != nil }
            try confirm(asked, "permission card appeared")
            let card = try require(await session.pendingPermission, "card")
            try expectEqual(card.title, "Read chart file")
            try expectEqual(card.options.map(\.name), ["Allow once", "Reject"])
            try expectEqual(card.id, RequestID.string("perm-1"))
            try expectEqual(await session.phase, .running)
            await session.answerPermission(optionId: "allow")
            let finished = await phase(session) { $0 == .ready }
            try confirm(finished, "turn finished after the answer, phase \(await session.phase)")
            try confirm(await session.pendingPermission == nil, "card cleared")
            try expectEqual(await kinds(session), ["user", "thought", "tool", "plan", "agent"])
            guard case .tool(let tool) = await session.transcript.items[2].kind else { throw CheckFailure(description: "tool item") }
            try expectEqual(tool.status, ToolCallStatus.completed)
            try expectEqual(tool.detail, "read ok")
            let echoed = await agentText(session)
            try confirm(echoed.contains("Permission chosen: allow."), "agent saw the answer")
            try confirm(echoed.contains("Blocks received: 3."), "three blocks reached the agent")
            try confirm(echoed.contains(prompt.summary), "chart summary reached the agent")
            try confirm(echoed.contains("LINK file:///tmp/charts/COINBASE_BTC-USD_5m.csv"), "csv link reached the agent")
            try expectEqual(await session.droppedMessages, 0)
            await session.stop()
            try expectEqual(await session.phase, .stopped)
            let gone = await isGone(pid)
            try confirm(gone, "child \(pid) is gone after stop")
        },
        Check(name: "fake agent auth scenario ends in needsLogin with the methods and the login hint") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("auth", workspace: workspace)
            let pid = try require(await session.processID, "pid")
            let reached = await phase(session) { if case .needsLogin = $0 { true } else { false } }
            try confirm(reached, "needsLogin, got \(await session.phase)")
            guard case .needsLogin(let message) = await session.phase else { throw CheckFailure(description: "phase") }
            for expected in ["claude /login", "Log in with Claude", "Claude Subscription", "Anthropic Console"] {
                try confirm(message.contains(expected), "message mentions \(expected): \(message)")
            }
            let gone = await isGone(pid)
            try confirm(gone, "child \(pid) is gone after needsLogin")
        },
        Check(name: "fake agent crash scenario ends in failed with the stderr line") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("crash", workspace: workspace)
            let ready = await phase(session) { $0 == .ready }
            try confirm(ready, "ready first")
            let pid = try require(await session.processID, "pid")
            await session.send([.text("go")], display: "go")
            let failed = await phase(session) { if case .failed = $0 { true } else { false } }
            try confirm(failed, "failed, got \(await session.phase)")
            guard case .failed(let message) = await session.phase else { throw CheckFailure(description: "phase") }
            try confirm(message.contains("status 3"), "exit status in message: \(message)")
            try confirm(await session.stderrTail.contains { $0.contains("fake agent boom") }, "stderr tail \(await session.stderrTail)")
            let gone = await isGone(pid)
            try confirm(gone, "child \(pid) is gone after the crash")
        },
        Check(name: "fake agent slow scenario: cancel returns to ready, answers the permission cancelled") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("slow", workspace: workspace)
            let ready = await phase(session) { $0 == .ready }
            try confirm(ready, "ready first")
            let pid = try require(await session.processID, "pid")
            await session.send([.text("stream")], display: "stream")
            let asked = await waitUntil(seconds: 20) { await session.pendingPermission != nil }
            try confirm(asked, "permission pending")
            let streaming = await waitUntil(seconds: 20) { await agentText(session).contains("tick 3") }
            try confirm(streaming, "chunks stream while running")
            try expectEqual(await session.phase, .running)
            await session.cancel()
            try confirm(await session.pendingPermission == nil, "pending permission cleared on cancel")
            let back = await phase(session) { $0 == .ready }
            try confirm(back, "ready after cancel, got \(await session.phase)")
            try confirm(await agentText(session).contains("permission outcome: cancelled"), "agent saw a cancelled outcome: \(await agentText(session))")
            try confirm(await notices(session).contains { $0.localizedCaseInsensitiveContains("cancelled") }, "cancelled notice \(await notices(session))")
            try confirm(await session.pendingPermission == nil, "still no pending permission")
            await session.stop()
            let gone = await isGone(pid)
            try confirm(gone, "child \(pid) is gone after stop")
        },
        Check(name: "fake agent unknown scenario: unknown updates, request and malformed lines do not break the turn") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("unknown", workspace: workspace)
            let ready = await phase(session) { $0 == .ready }
            try confirm(ready, "ready first")
            let pid = try require(await session.processID, "pid")
            await session.send([.text("hello")], display: "hello")
            let back = await waitUntil(seconds: 20) {
                let replied = await agentText(session).contains("normal reply")
                let settled = await session.phase == .ready
                return replied && settled
            }
            try confirm(back, "turn finished, phase \(await session.phase), text \(await agentText(session))")
            let text = await agentText(session)
            try confirm(text.contains("unknown request answered: -32601"), "unknown request answered -32601: \(text)")
            try confirm(text.contains("[hologram]"), "unknown content block rendered: \(text)")
            try expectEqual(await kinds(session), ["user", "agent"])
            try expectEqual(await session.droppedMessages, 2)
            await session.stop()
            let gone = await isGone(pid)
            try confirm(gone, "child \(pid) is gone after stop")
        },
        Check(name: "newSession replaces the agent process and clears the transcript") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await launch("happy", workspace: workspace)
            let ready = await phase(session) { $0 == .ready }
            try confirm(ready, "ready first")
            let first = try require(await session.processID, "first pid")
            await session.send([.text("hello")], display: "hello")
            let asked = await waitUntil(seconds: 20) { await session.pendingPermission != nil }
            try confirm(asked, "permission pending")
            await session.newSession()
            try confirm(await session.pendingPermission == nil, "permission dropped with the old session")
            try confirm(await session.transcript.items.isEmpty, "transcript cleared")
            let again = await phase(session) { $0 == .ready }
            try confirm(again, "ready again")
            let second = try require(await session.processID, "second pid")
            try confirm(first != second, "new process")
            let gone = await isGone(first)
            try confirm(gone, "old child \(first) is gone")
            try confirm(kill(second, 0) == 0, "new child is alive")
            await session.stop()
            let secondGone = await isGone(second)
            try confirm(secondGone, "new child \(second) is gone after stop")
        },
    ]
}

func require<Value>(_ value: Value?, _ message: @autoclosure () -> String, line: Int = #line) throws -> Value {
    guard let value else { throw CheckFailure(description: "\(message()) (line \(line))") }
    return value
}

func confirm(_ condition: Bool, _ message: String, line: Int = #line) throws {
    guard condition else { throw CheckFailure(description: "\(message) (line \(line))") }
}
