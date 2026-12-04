import SwiftUI

struct TabStripItem: Identifiable {
    let id: UUID
    let title: String
}

struct TabStripModel {
    var items: [TabStripItem]
    var selected: UUID
}

struct TabStripActions {
    var select: (UUID) -> Void = { _ in }
    var close: (UUID) -> Void = { _ in }
    var add: () -> Void = {}
}

struct AgentTabs: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let agent = model.agent
        AgentTabStrip(
            model: TabStripModel(items: agent.tabs.tabs.map { TabStripItem(id: $0.id, title: agent.title(of: $0)) }, selected: agent.tabs.selected),
            actions: TabStripActions(select: { agent.select($0) }, close: { agent.close($0) }, add: { agent.newSession() })
        )
    }
}

struct AgentTabStrip: View {
    let model: TabStripModel
    var actions = TabStripActions()
    var offscreen = false

    var body: some View {
        HStack(spacing: 4) {
            if offscreen {
                chips.fixedSize().frame(maxWidth: .infinity, alignment: .leading).clipped()
            } else {
                ScrollView(.horizontal, showsIndicators: false) { chips }
            }
            Button(action: actions.add) {
                Image(systemName: "plus").frame(width: 22, height: 22).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("New Session")
            .padding(.trailing, 10)
        }
        .padding(.vertical, 6)
    }

    private var chips: some View {
        HStack(spacing: 4) {
            ForEach(model.items) { item in
                AgentTabChip(item: item, selected: item.id == model.selected, select: { actions.select(item.id) }, close: { actions.close(item.id) })
            }
        }
        .padding(.leading, 10)
    }
}

struct AgentTabChip: View {
    let item: TabStripItem
    let selected: Bool
    let select: () -> Void
    let close: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 4) {
            Text(item.title)
                .font(.system(size: 12, weight: selected ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(selected ? .primary : .secondary)
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold)).frame(width: 14, height: 14).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(selected || hovering ? 1 : 0)
            .help("Close tab")
        }
        .padding(.leading, 9)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .frame(maxWidth: 170)
        .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.primary.opacity(0.1) : hovering ? Color.primary.opacity(0.05) : .clear))
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture(perform: select)
        .onHover { hovering = $0 }
    }
}
