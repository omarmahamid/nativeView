import AgentClient
import SwiftUI

struct HeaderModel {
    var title: String
    var status: String
    var tint: Color
    var sessions: [SessionSummary]?
    var currentSessionID: String?
    var canNew: Bool
    var canStop: Bool
    var canOpen: Bool
}

struct HeaderActions {
    var open: (SessionSummary) -> Void = { _ in }
    var newSession: () -> Void = {}
    var stop: () -> Void = {}
}

struct AgentHeaderBar: View {
    let model: HeaderModel
    var actions = HeaderActions()
    var offscreen = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(.headline).lineLimit(1).truncationMode(.tail)
                HStack(spacing: 5) {
                    Circle().fill(model.tint).frame(width: 7, height: 7)
                    Text(model.status).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let sessions = model.sessions { sessionsMenu(sessions) }
            Button("New Session", action: actions.newSession)
                .disabled(!model.canNew)
                .help("Start an empty conversation")
            Button("Stop", action: actions.stop)
                .disabled(!model.canStop)
                .help("Stop the current response")
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func sessionsMenu(_ sessions: [SessionSummary]) -> some View {
        if offscreen {
            Image(systemName: "clock.arrow.circlepath")
        } else {
            Menu {
                if sessions.isEmpty {
                    Text("No earlier sessions")
                }
                ForEach(sessions) { summary in
                    Button { actions.open(summary) } label: {
                        let text = Self.menuTitle(summary)
                        if summary.sessionId == model.currentSessionID {
                            Label(text, systemImage: "checkmark")
                        } else {
                            Text(text)
                        }
                    }
                    .disabled(!model.canOpen)
                }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Earlier sessions in this workspace")
        }
    }

    static func menuTitle(_ summary: SessionSummary) -> String {
        let title = summary.title ?? "Untitled session"
        let short = title.count > 48 ? String(title.prefix(48)) + "…" : title
        guard let date = summary.updatedAt else { return short }
        return "\(short)  ·  \(date.formatted(.relative(presentation: .named)))"
    }
}
