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
            case .ready, .running:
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
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                HStack(spacing: 5) {
                    Circle().fill(tint).frame(width: 7, height: 7)
                    Text(label).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("New Session") { session.newSession() }
                .disabled(session.phase == .stopped)
                .help("Restart the agent with an empty conversation")
            Button("Stop") { session.cancel() }
                .disabled(session.phase != .running)
                .help("Stop the current response")
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var title: String {
        guard let info = model.agent.session.agentInfo else { return "Claude" }
        return "\(info.displayName) \(info.version)"
    }

    private var label: String {
        switch model.agent.session.phase {
        case .stopped: "Stopped"
        case .starting: "Starting"
        case .ready: "Ready"
        case .running: "Working"
        case .failed: "Failed"
        case .needsLogin: "Sign-in needed"
        }
    }

    private var tint: Color {
        switch model.agent.session.phase {
        case .stopped: .gray
        case .starting: .orange
        case .ready: Theme.up
        case .running: .blue
        case .failed: Theme.down
        case .needsLogin: .yellow
        }
    }
}
