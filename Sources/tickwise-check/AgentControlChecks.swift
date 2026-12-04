import AgentClient
import Foundation

enum AgentControlChecks {
    static func ready(_ session: AgentSession) async -> Bool {
        await AgentSessionChecks.phase(session) { $0 == .ready }
    }

    static func rich(workspace: URL, remembered: RememberedChoices = RememberedChoices(), resume: String? = nil) async throws -> AgentSession {
        let session = await AgentSessionChecks.launch("rich", workspace: workspace, remembered: remembered, resume: resume)
        let isReady = await ready(session)
        try confirm(isReady, "ready, got \(await session.phase), stderr \(await session.stderrTail)")
        let announced = await waitUntil(seconds: 20) {
            let facts = await session.facts
            return facts.usage != nil && !facts.commands.isEmpty && facts.title != nil && !facts.history.isEmpty
        }
        try confirm(announced, "commands, title, usage and sessions arrived: \(await session.facts)")
        return session
    }

    static func settle(_ session: AgentSession, _ message: String, _ condition: @escaping @Sendable (SessionFacts) -> Bool) async throws {
        let done = await waitUntil(seconds: 20) {
            let facts = await session.facts
            return facts.pending.isEmpty && condition(facts)
        }
        try confirm(done, "\(message): \(await session.facts)")
    }

    static func stop(_ session: AgentSession) async throws {
        let pid = try require(await session.processID, "pid")
        await session.stop()
        let gone = await AgentSessionChecks.isGone(pid)
        try confirm(gone, "child \(pid) is gone after stop")
    }

    static func agentTexts(_ session: AgentSession) async -> [String] {
        await session.transcript.items.compactMap { item in
            if case .agent(let text) = item.kind { return text }
            return nil
        }
    }

    static func echoed(_ session: AgentSession, turn: Int) async throws -> [ContentBlock] {
        let arrived = await waitUntil(seconds: 20) {
            let texts = await agentTexts(session)
            let idle = await session.phase == .ready
            return texts.count > turn && idle
        }
        try confirm(arrived, "echo \(turn) arrived")
        let text = try require(await agentTexts(session)[turn].split(separator: " ", maxSplits: 1).last, "echo body")
        return try JSONDecoder().decode([ContentBlock].self, from: Data(text.utf8))
    }

    static let all: [Check] = [
        Check(name: "Rich agent: model, effort, mode, extras, commands, title, usage and sessions all come from what it advertises") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await rich(workspace: workspace)
            let facts = await session.facts
            try expectEqual(facts.model?.choices.map(\.name), ["Default", "Opus", "Fable", "Broken"])
            try expectEqual(facts.model?.selected, "default")
            try expectEqual(facts.effort?.choices.map(\.name), ["Low", "Medium", "High", "Max"])
            try expectEqual(facts.effort?.selectedName, "Medium")
            try expectEqual(facts.mode?.choices.map(\.name), ["Default", "Accept Edits", "Plan", "Bypass"])
            try expectEqual(facts.more.count, 2)
            try expectEqual(facts.commands.map(\.name), ["compact", "review", "context"])
            try expectEqual(facts.commands.first?.hint, "what to keep")
            try expectEqual(facts.title, "Fake chart chat")
            try expectEqual(facts.usage, ContextUsage(used: 1200, size: 200_000, cost: 0.0123, currency: "USD"))
            try expectEqual(facts.history.map(\.sessionId), ["hist-1", "hist-2"])
            try expectEqual(facts.history.map(\.title), ["Review AAPL", nil])
            try expectEqual(await session.capabilities.canReopenSessions, true)
            try expectEqual(await session.title, "Fake chart chat")
            try expectEqual(await session.droppedMessages, 0)
            try await stop(session)
        },
        Check(name: "Model and effort selection round trip, the agent's clamp wins and the choice is remembered") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await rich(workspace: workspace)
            let remembered = RememberedBox()
            await MainActor.run { session.onRemember = { choices in remembered.set(choices) } }
            let effort = try require(await session.facts.effort, "effort menu")
            await session.choose(effort, value: "max")
            try await settle(session, "effort is max") { $0.effort?.selected == "max" }
            let model = try require(await session.facts.model, "model menu")
            await session.choose(model, value: "fable")
            try await settle(session, "model is fable and effort was clamped") { $0.model?.selected == "fable" && $0.effort?.selected == "high" }
            let facts = await session.facts
            try expectEqual(facts.effort?.choices.map(\.value), ["low", "medium", "high"])
            let saved = remembered.get()
            try expectEqual(saved.values["model"], "fable")
            try expectEqual(saved.values["thought_level"], "max")
            try expectEqual(await session.remembered, saved)
            try await stop(session)
        },
        Check(name: "Mode and toggle selection: option path, current_mode_update sync, boolean toggle, refused choice") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = try await rich(workspace: workspace)
            let mode = try require(await session.facts.mode, "mode menu")
            await session.choose(mode, value: "acceptEdits")
            try await settle(session, "mode is acceptEdits") { $0.mode?.selected == "acceptEdits" && $0.modes?.current == "acceptEdits" }
            guard case .toggle(let fast)? = await session.facts.more.first else { throw CheckFailure(description: "fast mode toggle first") }
            try expect(!fast.isOn, "fast mode starts off")
            await session.toggle(fast)
            try await settle(session, "fast mode on") { facts in
                if case .toggle(let now)? = facts.more.first { return now.isOn }
                return false
            }
            let model = try require(await session.facts.model, "model menu")
            await session.choose(model, value: "broken")
            let told = await waitUntil(seconds: 20) { await AgentSessionChecks.notices(session).contains { $0.contains("Model unavailable") } }
            try confirm(told, "refusal reaches the user: \(await AgentSessionChecks.notices(session))")
            try await settle(session, "model unchanged after the refusal") { $0.model?.selected == "default" }
            try await stop(session)
        },
        Check(name: "Remembered choices are re-applied to a new session and skipped when no longer offered") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            var remembered = RememberedChoices()
            remembered.remember(.model, "fable")
            remembered.remember(.thoughtLevel, "max")
            remembered.remember(.mode, "plan")
            let session = try await rich(workspace: workspace, remembered: remembered)
            let facts = await session.facts
            try expectEqual(facts.model?.selected, "fable")
            try expectEqual(facts.effort?.selected, "medium")
            try expectEqual(facts.mode?.selected, "plan")
            try expectEqual(await session.phase, .ready)
            try await stop(session)
            var stale = RememberedChoices()
            stale.remember(.model, "retired-model")
            stale.remember(.mode, "nonsense")
            let again = try await rich(workspace: workspace, remembered: stale)
            let untouched = await again.facts
            try expectEqual(untouched.model?.selected, "default")
            try expectEqual(untouched.mode?.selected, "default")
            try expect(await AgentSessionChecks.notices(again).isEmpty, "skipped silently, no failure notice")
            try await stop(again)
        },
        Check(name: "Minimal agent: no model, effort, mode, commands, usage or session menus appear") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await AgentSessionChecks.launch("minimal", workspace: workspace)
            let isReady = await ready(session)
            try confirm(isReady, "ready")
            let facts = await session.facts
            try expect(facts.model == nil && facts.effort == nil && facts.mode == nil && facts.more.isEmpty, "no menus")
            try expect(facts.commands.isEmpty && facts.usage == nil && facts.title == nil && facts.history.isEmpty, "no facts")
            try expectEqual(await session.capabilities.canReopenSessions, false)
            await session.refreshSessions()
            await session.choose(ChoiceMenu(target: .option("model"), category: .model, title: "Model", choices: [ConfigChoice(value: "x", name: "X")], selected: "y", isPending: false), value: "x")
            await session.send([.text("hi")], display: "hi")
            let done = await waitUntil(seconds: 20) {
                let text = await AgentSessionChecks.agentText(session)
                let idle = await session.phase == .ready
                return text == "ok" && idle
            }
            try confirm(done, "plain turn still works")
            try expectEqual(await session.facts, facts)
            try expectEqual(await session.title, "hi")
            try await stop(session)
        },
        Check(name: "Legacy modes: an agent with only a mode list gets a mode menu driven by set_mode") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let session = await AgentSessionChecks.launch("modes", workspace: workspace)
            let isReady = await ready(session)
            try confirm(isReady, "ready")
            let facts = await session.facts
            try expectEqual(facts.mode?.target, ChoiceTarget.legacyMode)
            try expect(facts.model == nil && facts.effort == nil && facts.more.isEmpty, "only the mode menu")
            let mode = try require(facts.mode, "mode menu")
            await session.choose(mode, value: "plan")
            try await settle(session, "mode is plan") { $0.mode?.selected == "plan" && $0.modes?.current == "plan" }
            try await stop(session)
        },
    ]
}

final class RememberedBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = RememberedChoices()

    func set(_ next: RememberedChoices) {
        lock.lock()
        value = next
        lock.unlock()
    }

    func get() -> RememberedChoices {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}

final class UsedBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: String?

    func set(_ next: String) {
        lock.lock()
        value = next
        lock.unlock()
    }

    func get() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return value
    }
}
