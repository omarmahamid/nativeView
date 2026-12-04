import AgentClient
import SwiftUI

struct ToolCallRow: View {
    let call: ToolCallItem
    @State private var expanded = false

    private var hasDetail: Bool {
        !call.detail.isEmpty || call.input != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                if hasDetail { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: Self.symbol(for: call.kind)).frame(width: 16).foregroundStyle(.secondary)
                    Text(call.title).font(.callout).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 6)
                    StatusMark(status: call.status)
                    if hasDetail {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    if let input = call.input {
                        Text(input.compactText).foregroundStyle(.secondary)
                    }
                    if !call.detail.isEmpty {
                        Text(call.detail)
                    }
                }
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    static func symbol(for kind: ToolKind) -> String {
        switch kind {
        case .read: "doc.text"
        case .edit: "pencil"
        case .delete: "trash"
        case .move: "folder"
        case .search: "magnifyingglass"
        case .execute: "terminal"
        case .think: "brain"
        case .fetch: "globe"
        case .switchMode: "arrow.triangle.swap"
        case .other: "wrench.and.screwdriver"
        }
    }
}

struct StatusMark: View {
    let status: ToolCallStatus

    var body: some View {
        switch status {
        case .inProgress:
            ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 16, height: 16)
        case .completed:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.up)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.down)
        case .pending, .unknown:
            Image(systemName: "circle.dotted").foregroundStyle(.secondary)
        }
    }
}

struct PlanChecklist: View {
    let entries: [PlanEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Plan", systemImage: "list.bullet.clipboard").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: symbol(entry.status)).foregroundStyle(entry.status == .completed ? Theme.up : .secondary)
                    Text(entry.content)
                        .font(.callout)
                        .strikethrough(entry.status == .completed)
                        .foregroundStyle(entry.status == .completed ? .secondary : .primary)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    private func symbol(_ status: PlanEntryStatus) -> String {
        switch status {
        case .completed: "checkmark.circle.fill"
        case .inProgress: "circle.lefthalf.filled"
        case .pending, .unknown: "circle"
        }
    }
}

struct PermissionCard: View {
    @Environment(AppModel.self) private var model
    let prompt: PermissionPrompt

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Claude is asking for permission", systemImage: "hand.raised").font(.caption.weight(.semibold)).foregroundStyle(.orange)
            Text(prompt.title).font(.callout.weight(.medium)).textSelection(.enabled)
            if let input = prompt.input {
                Text(input.compactText)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            VStack(spacing: 6) {
                ForEach(prompt.options, id: \.optionId) { option in
                    if option.kind.isAllow {
                        Button { model.agent.session.answerPermission(optionId: option.optionId) } label: { optionLabel(option) }
                            .buttonStyle(.borderedProminent)
                    } else {
                        Button { model.agent.session.answerPermission(optionId: option.optionId) } label: { optionLabel(option) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange.opacity(0.4)))
    }

    private func optionLabel(_ option: PermissionOption) -> some View {
        Text(option.name).frame(maxWidth: .infinity)
    }
}
