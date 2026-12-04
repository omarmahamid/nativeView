import AgentClient
import SwiftUI

struct AgentComposer: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var agent = model.agent
        let enabled = agent.session.phase == .ready
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                chartChip(agent)
                Spacer()
                Button {
                    agent.includeChart = true
                    model.sendToAgent(AgentSettings.analysisPrompt)
                } label: {
                    Label("Analyze this chart", systemImage: "wand.and.stars")
                }
                .controlSize(.small)
                .disabled(!enabled || model.agentChartLabel == nil)
                .help("Send the chart on screen with a fixed analysis prompt")
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message Claude", text: $agent.draft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...6)
                    .onKeyPress(.return, phases: .down) { press in
                        if press.modifiers.contains(.shift) {
                            agent.draft += "\n"
                        } else {
                            send()
                        }
                        return .handled
                    }
                Button(action: send) { Image(systemName: "arrow.up.circle.fill").font(.title2) }
                    .buttonStyle(.plain)
                    .foregroundStyle(canSend ? Color.accentColor : Color.secondary)
                    .disabled(!canSend)
                    .help("Send (Return)")
            }
        }
        .disabled(!enabled)
        .padding(12)
    }

    private var canSend: Bool {
        model.agent.session.phase == .ready && !model.agent.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func chartChip(_ agent: AgentController) -> some View {
        let label = model.agentChartLabel
        return Button { agent.includeChart.toggle() } label: {
            Label(label ?? "No chart loaded", systemImage: agent.includeChart && label != nil ? "checkmark.circle.fill" : "circle")
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(agent.includeChart && label != nil ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(label == nil)
        .accessibilityLabel("Include chart")
        .help("Include the chart on screen with your message")
    }

    private func send() {
        guard canSend else { return }
        let text = model.agent.draft
        model.agent.draft = ""
        model.sendToAgent(text)
    }
}
