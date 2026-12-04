import AgentClient
import Foundation
import MarketCore

enum ToolWiringChecks {
    static let all: [Check] = [
        Check(name: "Chart CSV without indicators has only the six bar columns") {
            let lines = ChartExport.csv(ExportChecks.series(), last: 4, indicators: false).split(separator: "\n").map(String.init)
            try expectEqual(lines.count, 5)
            try expectEqual(lines[0], ChartExport.barHeader)
            try expect(lines.allSatisfy { $0.split(separator: ",", omittingEmptySubsequences: false).count == 6 }, "six cells per row")
            try expectEqual(ChartExport.header, "\(ChartExport.barHeader),ema20,ema50,vwap,rsi14,bb_upper,bb_mid,bb_lower,macd,macd_signal,macd_hist")
        },
        Check(name: "Agent guide template mentions the tools, replaces the phase 1 template and keeps user edits") {
            try expect(AgentWorkspace.phaseTwoGuide.hasPrefix(AgentWorkspace.phaseOneGuide), "the phase 2 guide extends the phase 1 guide")
            for expected in ["nativeview", "get_bars", "preferred way", "show_chart", "create_alert", "delete_alert", "bb_upper", "bb_mid", "bb_lower", "macd", "macd_signal", "macd_hist"] {
                try expect(AgentWorkspace.guide.contains(expected), "guide mentions \(expected)")
            }
            let root = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: root) }
            let fresh = AgentWorkspace(root: root.appendingPathComponent("fresh"))
            try fresh.prepare()
            try expectEqual(try String(contentsOf: fresh.guideFile, encoding: .utf8), AgentWorkspace.guide)
            let legacy = AgentWorkspace(root: root.appendingPathComponent("legacy"))
            try FileManager.default.createDirectory(at: legacy.root, withIntermediateDirectories: true)
            try Data(AgentWorkspace.phaseOneGuide.utf8).write(to: legacy.guideFile)
            try legacy.prepare()
            try expectEqual(try String(contentsOf: legacy.guideFile, encoding: .utf8), AgentWorkspace.guide)
            let edited = AgentWorkspace(root: root.appendingPathComponent("edited"))
            try FileManager.default.createDirectory(at: edited.root, withIntermediateDirectories: true)
            let mine = AgentWorkspace.phaseOneGuide + "\nmy own line\n"
            try Data(mine.utf8).write(to: edited.guideFile)
            try edited.prepare()
            try expectEqual(try String(contentsOf: edited.guideFile, encoding: .utf8), mine)
            try legacy.prepare()
            try expectEqual(try String(contentsOf: legacy.guideFile, encoding: .utf8), AgentWorkspace.guide)
            let phaseTwo = AgentWorkspace(root: root.appendingPathComponent("phase-two"))
            try FileManager.default.createDirectory(at: phaseTwo.root, withIntermediateDirectories: true)
            try Data(AgentWorkspace.phaseTwoGuide.utf8).write(to: phaseTwo.guideFile)
            try phaseTwo.prepare()
            try expectEqual(try String(contentsOf: phaseTwo.guideFile, encoding: .utf8), AgentWorkspace.guide)
            let editedPhaseTwo = AgentWorkspace(root: root.appendingPathComponent("edited-phase-two"))
            try FileManager.default.createDirectory(at: editedPhaseTwo.root, withIntermediateDirectories: true)
            let notes = AgentWorkspace.phaseTwoGuide + "\nmy own line\n"
            try Data(notes.utf8).write(to: editedPhaseTwo.guideFile)
            try editedPhaseTwo.prepare()
            try expectEqual(try String(contentsOf: editedPhaseTwo.guideFile, encoding: .utf8), notes)
        },
        Check(name: "Agent session passes mcpServers to session/new and shows the launch notice, also after a new session") {
            let workspace = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: workspace) }
            let server = McpServerConfig(name: "nativeview", command: "/opt/app/nativeview-mcp", env: [EnvVariable(name: "NATIVEVIEW_SOCKET", value: "/tmp/nv.sock")])
            let session = await AgentSession()
            await session.start(command: AgentSessionChecks.command("happy"), workspace: workspace, mcpServers: [server], notice: "tools are unavailable")
            let ready = await AgentSessionChecks.phase(session) { $0 == .ready }
            try confirm(ready, "ready, got \(await session.phase)")
            try expectEqual(await AgentSessionChecks.notices(session), ["tools are unavailable"])
            guard case .notice(let severity, _) = await session.transcript.items[0].kind else { throw CheckFailure(description: "notice first") }
            try expectEqual(severity, .warning)
            await session.send([.text("hi")], display: "hi")
            let asked = await waitUntil(seconds: 20) { await session.pendingPermission != nil }
            try confirm(asked, "permission pending")
            await session.answerPermission(optionId: "allow")
            let done = await AgentSessionChecks.phase(session) { $0 == .ready }
            try confirm(done, "turn finished")
            let text = await AgentSessionChecks.agentText(session)
            try confirm(text.contains("MCP servers: nativeview /opt/app/nativeview-mcp NATIVEVIEW_SOCKET=/tmp/nv.sock"), "agent saw the server: \(text)")
            await session.newSession()
            let again = await AgentSessionChecks.phase(session) { $0 == .ready }
            try confirm(again, "ready again")
            try expectEqual(await AgentSessionChecks.notices(session), ["tools are unavailable"])
            let pid = try require(await session.processID, "pid")
            await session.stop()
            let gone = await AgentSessionChecks.isGone(pid)
            try confirm(gone, "child \(pid) is gone after stop")
            let plain = await AgentSession()
            await plain.start(command: AgentSessionChecks.command("happy"), workspace: workspace, mcpServers: [])
            let plainReady = await AgentSessionChecks.phase(plain) { $0 == .ready }
            try confirm(plainReady, "plain ready")
            try confirm(await plain.transcript.items.isEmpty, "no notice without one")
            await plain.stop()
        },
    ]
}
