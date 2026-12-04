import AgentClient
import SwiftUI

struct PermissionRow: View {
    let prompt: PermissionPrompt
    var showsTool = true
    let onAnswer: (String) -> Void

    var body: some View {
        let summary = prompt.summary
        VStack(alignment: .leading, spacing: 5) {
            if showsTool {
                HStack(spacing: 6) {
                    Image(systemName: "hand.raised.fill").font(.system(size: 9)).foregroundStyle(.orange).frame(width: 12)
                    Text(summary.word).fontWeight(.semibold)
                    Text(summary.detail).lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(prompt.options, id: \.optionId) { option in
                    button(option)
                }
                Spacer(minLength: 0)
                Text("↩ \(prompt.allowChoice?.name ?? "allow")  esc \(prompt.rejectChoice?.name ?? "reject")")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .padding(.leading, 18)
        }
    }

    @ViewBuilder
    private func button(_ option: PermissionOption) -> some View {
        if option.optionId == prompt.allowChoice?.optionId {
            Button(option.name) { onAnswer(option.optionId) }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        } else {
            Button(option.name) { onAnswer(option.optionId) }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }
}
