import AgentClient
import AppKit
import MarketCore
import MarketTools
import Observation

@MainActor
@Observable
final class AgentController {
    let session = AgentSession()
    var composer = ComposerState()
    private(set) var focusToken = 0
    private(set) var lastSessionID: String?

    @ObservationIgnored private let workspace = AgentWorkspace.standard().root

    init() {
        let session = session
        let workspace = workspace
        lastSessionID = AgentPreferences.lastSession(in: workspace)
        session.onRemember = { AgentPreferences.save($0) }
        session.onSessionUsed = { [weak self] id in
            AgentPreferences.setLastSession(id, in: workspace)
            self?.lastSessionID = id
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { session.terminateNow() }
        }
    }

    var canResumeLast: Bool {
        guard let lastSessionID else { return false }
        return lastSessionID != session.sessionID
    }

    func start(resume: String? = nil) {
        try? AgentWorkspace(root: workspace).prepare()
        let server = McpBinary.serverConfig(socketPath: ToolSocketPath.resolved())
        let notice = server == nil ? "The market data tools are unavailable: \(McpBinary.name) was not found at \(McpBinary.path). Build the app with Scripts/bundle.sh." : nil
        session.start(command: AgentSettings.command, workspace: workspace, mcpServers: server.map { [$0] } ?? [], notice: notice, remembered: AgentPreferences.remembered(), resume: resume)
        requestFocus()
    }

    func resumeLast() {
        guard let lastSessionID else { return }
        if session.phase == .ready, session.capabilities.canReopenSessions {
            session.open(SessionSummary(sessionId: lastSessionID, cwd: workspace.path))
        } else if !session.phase.isActive {
            start(resume: lastSessionID)
        }
    }

    func cancelTurn() {
        let dropped = session.cancel()
        if !dropped.isEmpty { composer.restore(dropped.joined(separator: "\n")) }
    }

    func requestFocus() {
        focusToken += 1
    }
}
