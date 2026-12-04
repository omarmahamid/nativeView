import AgentClient
import SwiftUI

struct AgentSceneView: View {
    let scene: AgentScene

    var body: some View {
        VStack(spacing: 0) {
            if let tabs = scene.tabs {
                AgentTabStrip(model: tabs, offscreen: true)
                Divider()
            }
            AgentHeaderBar(model: scene.header, offscreen: true)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                if !scene.items.isEmpty || scene.permission != nil {
                    TranscriptRows(items: scene.items, queue: scene.queue, permission: scene.permission, running: scene.running, expandedTools: scene.expandedTools, onAnswer: { _ in })
                        .padding(14)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                if !scene.slash.isEmpty {
                    SlashMenuView(entries: scene.slash, selection: 0, onPick: { _ in })
                }
                HStack(alignment: .top, spacing: 8) {
                    Text(">")
                        .font(.system(size: 12.5, design: .monospaced).weight(.bold))
                        .foregroundStyle(Color.accentColor)
                    Text(scene.draft.isEmpty ? "Ask anything, or / for commands" : scene.draft)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(scene.draft.isEmpty ? .tertiary : .primary)
                    Spacer(minLength: 0)
                }
                AgentStatusLine(model: scene.status, offscreen: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .environment(\.staticGlyphs, true)
        .frame(width: scene.size.width, height: scene.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
