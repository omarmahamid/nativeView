import AgentClient
import SwiftUI

struct AgentItemView: View {
    let item: TranscriptItem
    var isStreaming = false
    var expandedTools: Set<String> = []

    var body: some View {
        switch item.kind {
        case .user(let text):
            PromptLine(text: text)
        case .attachment(let label):
            Label(label, systemImage: "paperclip")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
        case .agent(let text):
            MarkdownView(text: text, isStreaming: isStreaming)
        case .thought(let text):
            ThoughtRow(text: text, isStreaming: isStreaming)
        case .tool(let call):
            ToolCallRow(call: call, expanded: expandedTools.contains(call.toolCallId))
        case .plan(let entries):
            PlanChecklist(entries: entries)
        case .notice(let severity, let text):
            NoticeLine(severity: severity, text: text)
        }
    }
}

struct PromptLine: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(">")
                .font(.system(.callout, design: .monospaced).weight(.bold))
                .foregroundStyle(Color.accentColor)
            Text(text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.09))
    }
}

struct ThoughtRow: View {
    let text: String
    let isStreaming: Bool
    @State private var expanded = false

    init(text: String, isStreaming: Bool, expanded: Bool = false) {
        self.text = text
        self.isStreaming = isStreaming
        _expanded = State(initialValue: expanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { expanded.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right").font(.system(size: 8, weight: .bold))
                    Text(isStreaming ? "Thinking…" : "Thought")
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                Text(text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 13)
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.tertiary)
    }
}

struct NoticeLine: View {
    let severity: NoticeSeverity
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(severity == .error ? Theme.down : .secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var symbol: String {
        switch severity {
        case .error: "exclamationmark.octagon"
        case .warning: "exclamationmark.triangle"
        case .info, .other: "info.circle"
        }
    }
}

struct PlanChecklist: View {
    let entries: [PlanEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: symbol(entry.status))
                        .font(.system(size: 10))
                        .foregroundStyle(entry.status == .completed ? Theme.up : .secondary)
                    Text(entry.content)
                        .font(.system(size: 12))
                        .strikethrough(entry.status == .completed)
                        .foregroundStyle(entry.status == .completed ? .secondary : .primary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func symbol(_ status: PlanEntryStatus) -> String {
        switch status {
        case .completed: "checkmark.square.fill"
        case .inProgress: "square.lefthalf.filled"
        case .pending, .unknown: "square"
        }
    }
}
