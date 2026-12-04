import AgentClient
import Foundation

enum AgentFlowChecks {
    static let all: [Check] = [
        Check(name: "Sessions: listing, loading replays the history, prompts continue in the loaded session, unknown ids fall back to a new one") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await AgentControlChecks.rich(workspace: workspace)
            let used = UsedBox()
            await MainActor.run { session.onSessionUsed = { id in used.set(id) } }
            let first = try require(await session.processID, "pid")
            let target = try require(await session.facts.history.first, "history")
            await session.open(target)
            let loaded = await waitUntil(seconds: 40) {
                let current = await session.sessionID
                return await session.phase == .ready && current == "hist-1"
            }
            try confirm(loaded, "loaded, phase \(await session.phase), notices \(await AgentSessionChecks.notices(session))")
            try expectEqual(await AgentSessionChecks.kinds(session), ["user", "agent", "tool"])
            guard case .user(let question) = await session.transcript.items[0].kind else { throw CheckFailure(description: "user item") }
            try expectEqual(question, "Earlier question in hist-1")
            try expectEqual(await AgentControlChecks.agentTexts(session), ["Earlier answer in hist-1."])
            try expectEqual(used.get(), "hist-1")
            let second = try require(await session.processID, "second pid")
            try confirm(first != second, "a fresh process serves the loaded session")
            let isGone = await AgentSessionChecks.isGone(first)
            try confirm(isGone, "the old process is gone")
            await session.send([.text("continue")], display: "continue")
            let replied = await waitUntil(seconds: 20) {
                let texts = await AgentControlChecks.agentTexts(session)
                let idle = await session.phase == .ready
                return texts.contains("reply to: continue") && idle
            }
            try confirm(replied, "a prompt in the loaded session is answered: \(await AgentControlChecks.agentTexts(session))")
            await session.open(SessionSummary(sessionId: "gone", cwd: workspace.path))
            let fellBack = await waitUntil(seconds: 40) {
                let current = await session.sessionID
                return await session.phase == .ready && current == "fake-session-1"
            }
            try confirm(fellBack, "fell back to a new session, phase \(await session.phase)")
            try confirm(await AgentSessionChecks.notices(session).contains { $0.contains("Could not reopen") }, "the failure is explained: \(await AgentSessionChecks.notices(session))")
            try await AgentControlChecks.stop(session)
        },
        Check(name: "Resume on start loads the remembered session and replays it") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await AgentControlChecks.rich(workspace: workspace, resume: "hist-2")
            try expectEqual(await session.sessionID, "hist-2")
            try expectEqual(await AgentSessionChecks.kinds(session), ["user", "agent", "tool"])
            try expectEqual(await AgentControlChecks.agentTexts(session), ["Earlier answer in hist-2."])
            try await AgentControlChecks.stop(session)
        },
        Check(name: "A prompt sent while a turn runs is queued, goes out when the turn ends, and cancel hands unsent prompts back") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await AgentControlChecks.rich(workspace: workspace)
            let accepted = await session.send([.text("first")], display: "first")
            let queued = await session.send([.text("second")], display: "second")
            try confirm(accepted && queued, "both accepted")
            try expectEqual(await session.phase, .running)
            try expectEqual(await session.queue.map(\.display), ["second"])
            let drained = await waitUntil(seconds: 30) {
                let texts = await AgentControlChecks.agentTexts(session)
                let idle = await session.phase == .ready
                return texts.count == 2 && idle
            }
            try confirm(drained, "both turns ran: \(await AgentControlChecks.agentTexts(session))")
            try expectEqual(await AgentControlChecks.agentTexts(session), ["reply to: first", "reply to: second"])
            try expectEqual(await AgentSessionChecks.kinds(session), ["user", "agent", "user", "agent"])
            try expect(await session.queue.isEmpty, "queue drained")
            await session.send([.text("third")], display: "third")
            await session.send([.text("fourth")], display: "fourth")
            let dropped = await session.cancel()
            try expectEqual(dropped, ["fourth"])
            try expect(await session.queue.isEmpty, "cancel empties the queue")
            let back = await waitUntil(seconds: 30) { await session.phase == .ready }
            try confirm(back, "ready again")
            let users = await AgentSessionChecks.kinds(session).filter { $0 == "user" }.count
            try expectEqual(users, 3)
            let refused = await session.send([.text("x")], display: "x")
            try confirm(refused, "ready accepts again")
            try await AgentControlChecks.stop(session)
            let stopped = await session.send([.text("x")], display: "x")
            try confirm(!stopped, "a stopped session refuses")
        },
        Check(name: "Drift regression: by default only the typed text reaches the agent, no resource, no link, no chart") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await AgentSessionChecks.launch("echo", workspace: workspace)
            let isReady = await AgentControlChecks.ready(session)
            try confirm(isReady, "ready")
            try confirm(await session.supportsEmbeddedContext, "embedded context is available, so only the default decides")
            let chart = AgentSessionChecks.chartPrompt(embedded: true)
            var composer = ComposerState()
            composer.draft = "whats up ?"
            let submission = try require(composer.submit(), "submission")
            let blocks = AgentPrompt.blocks(for: submission, attachment: chart.attachment, embeddedContext: true)
            await session.send(blocks, display: submission.text)
            let received = try await AgentControlChecks.echoed(session, turn: 0)
            try expectEqual(received, [.text("whats up ?")])
            let raw = await AgentControlChecks.agentTexts(session)[0]
            for banned in ["resource", "Chart:", ".csv", "nativeview://"] {
                try confirm(!raw.contains(banned), "the prompt must not mention \(banned): \(raw)")
            }
            try await AgentControlChecks.stop(session)
        },
        Check(name: "Attach chart sends the summary once and is off for the next message; Analyze attaches it too") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await AgentSessionChecks.launch("echo", workspace: workspace)
            let isReady = await AgentControlChecks.ready(session)
            try confirm(isReady, "ready")
            let chart = AgentSessionChecks.chartPrompt(embedded: true)
            var composer = ComposerState()
            composer.attachChart = true
            composer.draft = "what is the trend?"
            let first = try require(composer.submit(), "first")
            await session.send(AgentPrompt.blocks(for: first, attachment: chart.attachment, embeddedContext: true), display: first.text, attachment: "chart")
            let withChart = try await AgentControlChecks.echoed(session, turn: 0)
            try expectEqual(withChart.count, 3)
            try expectEqual(withChart.first, .text("what is the trend?"))
            try confirm(withChart.contains { $0.displayText == chart.summary }, "the summary reached the agent")
            try expect(!composer.attachChart, "control is off after the send")
            composer.draft = "and the volume?"
            let second = try require(composer.submit(), "second")
            await session.send(AgentPrompt.blocks(for: second, attachment: chart.attachment, embeddedContext: true), display: second.text)
            let plain = try await AgentControlChecks.echoed(session, turn: 1)
            try expectEqual(plain, [.text("and the volume?")])
            let analysis = ComposerState.analysis()
            await session.send(AgentPrompt.blocks(for: analysis, attachment: chart.attachment, embeddedContext: true), display: analysis.text)
            let analysed = try await AgentControlChecks.echoed(session, turn: 2)
            try expectEqual(analysed.count, 3)
            try expectEqual(analysed.first, .text(AgentPrompt.analysis))
            try expectEqual(await AgentSessionChecks.kinds(session), ["user", "attachment", "agent", "user", "agent", "user", "agent"])
            try await AgentControlChecks.stop(session)
        },
    ]
}
