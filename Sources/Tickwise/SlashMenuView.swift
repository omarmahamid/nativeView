import AgentClient
import SwiftUI

struct SlashMenuView: View {
    let entries: [SlashEntry]
    let selection: Int
    let onPick: (SlashEntry) -> Void

    private static let visible = 7

    var body: some View {
        let window = Self.window(count: entries.count, selection: selection)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(window, id: \.self) { index in
                row(entries[index], selected: index == selection)
            }
            if entries.count > Self.visible {
                Text("\(entries.count) commands").font(.system(size: 10)).foregroundStyle(.tertiary).padding(.horizontal, 8).padding(.top, 3)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
    }

    static func window(count: Int, selection: Int) -> [Int] {
        guard count > visible else { return Array(0..<count) }
        let start = min(max(selection - visible + 1, 0), count - visible)
        return Array(start..<(start + visible))
    }

    private func row(_ entry: SlashEntry, selected: Bool) -> some View {
        Button { onPick(entry) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("/\(entry.name)")
                    .font(.system(size: 12, design: .monospaced).weight(.medium))
                    .foregroundStyle(isClient(entry) ? Color.accentColor : .primary)
                if let hint = entry.hint {
                    Text(hint).font(.system(size: 11)).foregroundStyle(.tertiary).lineLimit(1)
                }
                Text(entry.description).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 0)
                if isClient(entry) {
                    Text("app").font(.system(size: 9, weight: .semibold)).foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.accentColor.opacity(0.18) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func isClient(_ entry: SlashEntry) -> Bool {
        if case .client = entry.source { return true }
        return false
    }
}
