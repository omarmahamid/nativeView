import SwiftUI

struct AgentStartView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles").font(.system(size: 34)).foregroundStyle(.secondary)
            Button("Start Claude") { model.agent.start() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            if model.agent.canResumeLast {
                Button("Resume last session") { model.agent.resumeLast() }
                    .controlSize(.small)
            }
            Text("Runs the Claude ACP adapter and uses your existing Claude Code login.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct AgentStartingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView().controlSize(.large)
            Text("Starting Claude").font(.headline)
            Text("First start can take a minute while npx downloads the adapter.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct AgentNoticeView: View {
    @Environment(AppModel.self) private var model
    let title: String
    let message: String
    let symbol: String
    let tail: [String]

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
            if !tail.isEmpty {
                DisclosureGroup("Agent output") {
                    ScrollView {
                        Text(tail.joined(separator: "\n"))
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 180)
                }
                .font(.caption)
            }
            Button("Retry") { model.agent.start() }
                .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
