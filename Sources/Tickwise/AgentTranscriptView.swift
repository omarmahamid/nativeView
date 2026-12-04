import AgentClient
import SwiftUI

enum TranscriptSpacing {
    static func gap(_ previous: TranscriptKind, _ next: TranscriptKind) -> CGFloat {
        switch (previous, next) {
        case (.tool, .tool): 2
        case (.user, .attachment): 3
        case (.attachment, _): 8
        case (.thought, _), (_, .thought): 5
        case (.tool, _), (_, .tool): 7
        case (.user, _): 9
        default: 12
        }
    }
}

struct TranscriptRows: View {
    let items: [TranscriptItem]
    let queue: [String]
    let permission: PermissionPrompt?
    let running: Bool
    var expandedTools: Set<String> = []
    var lazy = false
    let onAnswer: (String) -> Void

    var body: some View {
        if lazy {
            LazyVStack(alignment: .leading, spacing: 0) { content }.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 0) { content }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var content: some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            AgentItemView(item: item, isStreaming: running && index == items.count - 1, expandedTools: expandedTools)
                .padding(.top, index == 0 ? 0 : TranscriptSpacing.gap(items[index - 1].kind, item.kind))
        }
        Group {
            if let permission {
                PermissionRow(prompt: permission, showsTool: !pairsWithLastTool(permission), onAnswer: onAnswer)
                    .padding(.top, pairsWithLastTool(permission) ? 4 : 8)
            }
            ForEach(Array(queue.enumerated()), id: \.offset) { _, text in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(">").font(.system(.callout, design: .monospaced).weight(.bold))
                    Text(text).lineLimit(2)
                    Spacer(minLength: 0)
                    Text("queued").font(.caption2)
                }
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 10)
                .padding(.top, 8)
            }
            if running && permission == nil {
                HStack(spacing: 6) {
                    Spinner().frame(width: 12, height: 12)
                    Text("Working").font(.system(size: 11.5)).foregroundStyle(.tertiary)
                }
                .padding(.top, 10)
                .padding(.leading, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension TranscriptRows {
    func pairsWithLastTool(_ prompt: PermissionPrompt) -> Bool {
        guard let id = prompt.toolCallId, case .tool(let call)? = items.last?.kind else { return false }
        return call.toolCallId == id
    }
}

struct AgentTranscriptView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.agent.session
        ScrollView {
            if session.transcript.items.isEmpty && session.phase == .ready {
                AgentEmptyView()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    TranscriptRows(
                        items: session.transcript.items,
                        queue: session.queue.map(\.display),
                        permission: session.pendingPermission,
                        running: session.phase == .running,
                        lazy: true,
                        onAnswer: { id in
                            session.answerPermission(optionId: id)
                            model.agent.requestFocus()
                        }
                    )
                    if session.phase == .loading {
                        Label("Opening session", systemImage: "clock.arrow.circlepath")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
            }
        }
        .defaultScrollAnchor(.bottom)
    }
}

struct AgentEmptyView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 10) {
            Text("Ask anything. Type / for commands.")
                .font(.callout)
                .foregroundStyle(.secondary)
            if model.agent.canResumeLast && model.agent.session.capabilities.canReopenSessions {
                Button("Resume last session") { model.agent.resumeLast() }
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}
