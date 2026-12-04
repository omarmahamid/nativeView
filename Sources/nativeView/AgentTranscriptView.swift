import AgentClient
import SwiftUI

struct AgentTranscriptView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.agent.session
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(session.transcript.items) { item in
                    AgentItemView(item: item)
                }
                if let prompt = session.pendingPermission {
                    PermissionCard(prompt: prompt)
                }
                if session.phase == .running && session.pendingPermission == nil {
                    ProgressView().controlSize(.small).padding(.leading, 2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .defaultScrollAnchor(.bottom)
    }
}

struct AgentItemView: View {
    let item: TranscriptItem

    var body: some View {
        switch item.kind {
        case .user(let text):
            HStack {
                Spacer(minLength: 48)
                Text(text)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
            }
        case .agent(let text):
            MarkdownText(text: text)
        case .thought(let text):
            DisclosureGroup {
                Text(text).font(.callout).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Label("Thinking", systemImage: "brain")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        case .tool(let call):
            ToolCallRow(call: call)
        case .plan(let entries):
            PlanChecklist(entries: entries)
        case .notice(let severity, let text):
            Label(text, systemImage: severity == .error ? "exclamationmark.octagon" : severity == .warning ? "exclamationmark.triangle" : "info.circle")
                .font(.caption)
                .foregroundStyle(severity == .error ? Theme.down : .secondary)
        }
    }
}

struct MarkdownText: View {
    let text: String

    var body: some View {
        Group {
            if let attributed = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                Text(attributed)
            } else {
                Text(text)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
