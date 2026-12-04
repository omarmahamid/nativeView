import AgentClient
import Foundation

enum SessionTabsChecks {
    static func holds(_ tabs: SessionTabs) -> Bool {
        let ids = tabs.tabs.map(\.id)
        let sessions = tabs.tabs.compactMap(\.sessionID)
        return !ids.isEmpty && Set(ids).count == ids.count && ids.contains(tabs.selected) && Set(sessions).count == sessions.count
    }

    static func restored(_ json: String) -> SessionTabs {
        SessionTabs.restored(from: Data(json.utf8), lastSession: nil)
    }

    static let all: [Check] = [
        Check(name: "Tabs: a new list has one empty selected tab, add selects the new tab, a held session id selects its holder instead of adding") {
            var tabs = SessionTabs()
            try expectEqual(tabs.tabs.count, 1)
            try expectEqual(tabs.tabs[0].sessionID, nil)
            try expectEqual(tabs.selected, tabs.tabs[0].id)
            let first = tabs.tabs[0].id
            let second = tabs.add()
            try expectEqual(tabs.tabs.map(\.id), [first, second])
            try expectEqual(tabs.selected, second)
            let opened = tabs.add(sessionID: "s-1", title: "Earlier")
            try expectEqual(tabs.tab(opened)?.title, "Earlier")
            tabs.select(first)
            try expectEqual(tabs.add(sessionID: "s-1"), opened)
            try expectEqual(tabs.tabs.count, 3)
            try expectEqual(tabs.selected, opened)
            tabs.select(UUID())
            try expectEqual(tabs.selected, opened)
        },
        Check(name: "Tabs: closing the selected tab selects a neighbour, closing another keeps the selection, closing the last leaves one fresh tab") {
            var tabs = SessionTabs()
            let a = tabs.tabs[0].id
            let b = tabs.add()
            let c = tabs.add()
            let d = tabs.add()
            tabs.select(b)
            tabs.close(b)
            try expectEqual(tabs.tabs.map(\.id), [a, c, d])
            try expectEqual(tabs.selected, c)
            tabs.close(a)
            try expectEqual(tabs.selected, c)
            tabs.select(d)
            tabs.close(d)
            try expectEqual(tabs.selected, c)
            tabs.close(UUID())
            try expectEqual(tabs.tabs.map(\.id), [c])
            tabs.bind(c, to: "s-9")
            tabs.close(c)
            try expectEqual(tabs.tabs.count, 1)
            try confirm(tabs.tabs[0].id != c, "a fresh tab replaces the closed one")
            try expectEqual(tabs.tabs[0].sessionID, nil)
            try expectEqual(tabs.selected, tabs.tabs[0].id)
        },
        Check(name: "Tabs: binding a session id moves it off any other holder, retitle and lookup work, unknown tabs are ignored") {
            var tabs = SessionTabs()
            let a = tabs.tabs[0].id
            let b = tabs.add()
            tabs.bind(a, to: "s-1")
            try expectEqual(tabs.tab(holding: "s-1")?.id, a)
            tabs.bind(b, to: "s-1")
            try expectEqual(tabs.tab(holding: "s-1")?.id, b)
            try expectEqual(tabs.tab(a)?.sessionID, nil)
            tabs.retitle(b, to: "BTC levels")
            try expectEqual(tabs.tab(b)?.title, "BTC levels")
            let before = tabs
            tabs.bind(UUID(), to: "s-2")
            tabs.retitle(UUID(), to: "x")
            try expectEqual(tabs, before)
            try expectEqual(tabs.tab(holding: "none"), nil)
            try confirm(holds(tabs), "invariants hold")
        },
        Check(name: "Tabs: the list survives an encode and restore with order, selection, titles and session ids intact") {
            var tabs = SessionTabs()
            let a = tabs.tabs[0].id
            tabs.bind(a, to: "s-1")
            tabs.retitle(a, to: "First")
            let b = tabs.add(sessionID: "s-2", title: "Second")
            tabs.add()
            tabs.select(b)
            let restored = SessionTabs.restored(from: tabs.encoded(), lastSession: "ignored")
            try expectEqual(restored, tabs)
        },
        Check(name: "Tabs: damaged or empty stored data restores to one empty tab, odd data is repaired to hold the invariants") {
            for junk in ["", "not json", "[]", "{}", #"{"tabs":[]}"#, #"{"tabs":"x"}"#, #"{"tabs":[{"id":"nope"}]}"#] {
                let tabs = restored(junk)
                try expectEqual(tabs.tabs.count, 1)
                try expectEqual(tabs.tabs[0].sessionID, nil)
                try confirm(holds(tabs), "invariants for \(junk)")
            }
            let id = "11111111-1111-1111-1111-111111111111"
            let other = "22222222-2222-2222-2222-222222222222"
            let repaired = restored(#"{"tabs":[{"id":"\#(id)","sessionID":"s"},{"id":"\#(id)","sessionID":"t"},{"id":"\#(other)","sessionID":"s"}],"selected":"33333333-3333-3333-3333-333333333333"}"#)
            try expectEqual(repaired.tabs.map(\.id.uuidString), [id, other])
            try expectEqual(repaired.tabs.map(\.sessionID), ["s", nil])
            try expectEqual(repaired.selected.uuidString, id)
            try confirm(SessionTabs.restored(from: nil, lastSession: nil).tabs.count == 1, "nothing stored gives one tab")
        },
        Check(name: "Tabs: with no stored list the last session id seeds one bound tab, a stored list wins over the seed") {
            let seeded = SessionTabs.restored(from: nil, lastSession: "hist-1")
            try expectEqual(seeded.tabs.count, 1)
            try expectEqual(seeded.tabs[0].sessionID, "hist-1")
            try expectEqual(seeded.selected, seeded.tabs[0].id)
            let stored = SessionTabs()
            let restored = SessionTabs.restored(from: stored.encoded(), lastSession: "hist-1")
            try expectEqual(restored.tabs[0].sessionID, nil)
        },
        Check(name: "Tabs: a restored tab bound to a session id reopens it through session/load, replays it and stays bound") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            var saved = SessionTabs()
            saved.bind(saved.selected, to: "hist-2")
            let tabs = SessionTabs.restored(from: saved.encoded(), lastSession: nil)
            let target = try require(tabs.tab(tabs.selected)?.sessionID, "stored session id")
            let used = UsedBox()
            let session = await AgentSession()
            await MainActor.run { session.onSessionUsed = { id in used.set(id) } }
            await session.start(command: AgentSessionChecks.command("rich"), workspace: workspace, mcpServers: [], resume: target)
            let ready = await AgentControlChecks.ready(session)
            try confirm(ready, "ready, got \(await session.phase), stderr \(await session.stderrTail)")
            try expectEqual(await session.sessionID, "hist-2")
            try expectEqual(await AgentSessionChecks.kinds(session), ["user", "agent", "tool"])
            try expectEqual(await AgentControlChecks.agentTexts(session), ["Earlier answer in hist-2."])
            try expectEqual(used.get(), "hist-2")
            var bound = tabs
            bound.bind(bound.selected, to: try require(used.get(), "used id"))
            try expectEqual(bound, tabs)
            try await AgentControlChecks.stop(session)
        },
    ]
}
