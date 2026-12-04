import AgentClient
import SwiftUI

struct MarkdownView: View {
    let text: String
    var isStreaming = false

    var body: some View {
        MarkdownBlocksView(blocks: MarkdownParser.parse(text, streaming: isStreaming), depth: 0)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MarkdownBlocksView: View {
    let blocks: [MarkdownBlock]
    let depth: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(block: block, depth: depth)
            }
        }
    }
}

struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let depth: Int

    var body: some View {
        switch block {
        case .heading(let level, let text):
            Text(MarkdownInline.attributed(text))
                .font(headingFont(level))
                .padding(.top, level <= 2 ? 4 : 2)
        case .paragraph(let text):
            Text(MarkdownInline.attributed(text))
        case .list(let list):
            MarkdownListView(list: list, level: 0)
        case .code(_, let text, _):
            let code = Text(text.isEmpty ? " " : text)
                .font(.system(.callout, design: .monospaced))
                .fixedSize(horizontal: true, vertical: true)
                .padding(10)
            ViewThatFits(in: .horizontal) {
                code.frame(maxWidth: .infinity, alignment: .leading)
                ScrollView(.horizontal) { code }
            }
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
        case .quote(let inner):
            HStack(alignment: .top, spacing: 8) {
                Rectangle().fill(Color.secondary.opacity(0.5)).frame(width: 3)
                MarkdownBlocksView(blocks: inner, depth: depth + 1).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        case .rule:
            Divider().padding(.vertical, 4)
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .title3.weight(.bold)
        case 2: .headline
        case 3: .subheadline.weight(.bold)
        default: .subheadline.weight(.semibold)
        }
    }
}

struct MarkdownListView: View {
    let list: MarkdownList
    let level: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { offset, item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(marker(offset))
                        .font(.body.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 16, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 4) {
                        if !item.text.isEmpty { Text(MarkdownInline.attributed(item.text)) }
                        ForEach(Array(item.children.enumerated()), id: \.offset) { _, child in
                            MarkdownListView(list: child, level: level + 1)
                        }
                    }
                }
            }
        }
    }

    private func marker(_ offset: Int) -> String {
        if list.ordered { return "\(list.start + offset)." }
        return level == 0 ? "•" : "◦"
    }
}
