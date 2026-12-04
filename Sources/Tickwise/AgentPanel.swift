import AgentClient
import SwiftUI

struct AgentPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.agent.session
        VStack(spacing: 0) {
            AgentHeader()
            Divider()
            switch session.phase {
            case .stopped:
                AgentStartView()
            case .starting:
                AgentStartingView()
            case .needsLogin(let message):
                AgentNoticeView(title: "Sign in to Claude", message: message, symbol: "person.crop.circle.badge.exclamationmark", tail: [])
            case .failed(let message):
                AgentNoticeView(title: "Claude stopped", message: message, symbol: "exclamationmark.triangle", tail: session.stderrTail)
            case .ready, .running, .loading:
                AgentTranscriptView()
                Divider()
                AgentComposer()
            }
        }
        .background(.background)
    }
}

struct AgentHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.agent.session
        AgentHeaderBar(
            model: HeaderModel(
                title: session.title ?? "Claude",
                status: Self.label(session.phase),
                tint: Self.tint(session.phase),
                sessions: session.capabilities.canReopenSessions ? session.facts.history : nil,
                currentSessionID: session.sessionID,
                canNew: session.phase != .stopped,
                canStop: session.phase == .running,
                canOpen: session.phase == .ready
            ),
            actions: HeaderActions(
                open: { session.open($0) },
                newSession: { session.newSession() },
                stop: { model.agent.cancelTurn() }
            )
        )
        .help(session.agentInfo.map { "\($0.displayName) \($0.version)" } ?? "Claude")
    }

    static func label(_ phase: AgentPhase) -> String {
        switch phase {
        case .stopped: "Stopped"
        case .starting: "Starting"
        case .loading: "Opening session"
        case .ready: "Ready"
        case .running: "Working"
        case .failed: "Failed"
        case .needsLogin: "Sign-in needed"
        }
    }

    static func tint(_ phase: AgentPhase) -> Color {
        switch phase {
        case .stopped: .gray
        case .starting, .loading: .orange
        case .ready: Theme.up
        case .running: .blue
        case .failed: Theme.down
        case .needsLogin: .yellow
        }
    }
}
