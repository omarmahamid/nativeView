import AgentClient
import SwiftUI

struct StatusLineModel {
    var menus: [ChoiceMenu]
    var more: [MoreControl]
    var usage: String?
    var chartLabel: String?
    var attachChart: Bool
    var canAnalyze: Bool
}

struct StatusLineActions {
    var choose: (ChoiceMenu, String) -> Void = { _, _ in }
    var toggle: (ToggleControl) -> Void = { _ in }
    var setAttach: (Bool) -> Void = { _ in }
    var analyze: () -> Void = {}
}

struct AgentStatusLine: View {
    let model: StatusLineModel
    var actions = StatusLineActions()
    var offscreen = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(model.menus.enumerated()), id: \.element.id) { index, menu in
                if index > 0 { Text("·").foregroundStyle(.quaternary) }
                menuView(menu)
            }
            if !model.more.isEmpty { moreMenu }
            Spacer(minLength: 8)
            if let usage = model.usage {
                Text(usage).foregroundStyle(.tertiary).lineLimit(1).help("Context used / window (cost when the agent reports it)")
            }
            attachButton
            analyzeButton
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    }

    private func label(_ text: String, dimmed: Bool = false) -> some View {
        HStack(spacing: 2) {
            Text(text).lineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 7, weight: .bold)).foregroundStyle(.tertiary)
        }
        .opacity(dimmed ? 0.6 : 1)
    }

    @ViewBuilder
    private func menuView(_ menu: ChoiceMenu) -> some View {
        if offscreen {
            label(menu.selectedName, dimmed: menu.isPending)
        } else {
            Menu { choices(menu) } label: { label(menu.selectedName, dimmed: menu.isPending) }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(menu.title)
        }
    }

    @ViewBuilder
    private func choices(_ menu: ChoiceMenu) -> some View {
        ForEach(Array(menu.sections.enumerated()), id: \.offset) { _, section in
            if let title = section.title {
                Section(title) { items(menu, section.choices) }
            } else {
                items(menu, section.choices)
            }
        }
    }

    private func items(_ menu: ChoiceMenu, _ choices: [ConfigChoice]) -> some View {
        ForEach(choices) { choice in
            Button { actions.choose(menu, choice.value) } label: {
                if choice.value == menu.selected {
                    Label(choice.name, systemImage: "checkmark")
                } else {
                    Text(choice.name)
                }
            }
            .help(choice.description ?? "")
        }
    }

    @ViewBuilder
    private var moreMenu: some View {
        if offscreen {
            Image(systemName: "ellipsis")
        } else {
            Menu {
                ForEach(model.more) { control in
                    switch control {
                    case .choice(let menu): Menu(menu.title) { choices(menu) }
                    case .toggle(let toggle):
                        Button { actions.toggle(toggle) } label: {
                            if toggle.isOn { Label(toggle.title, systemImage: "checkmark") } else { Text(toggle.title) }
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More options")
        }
    }

    private var attachButton: some View {
        Button { actions.setAttach(!model.attachChart) } label: {
            Label("Chart", systemImage: model.attachChart ? "paperclip.circle.fill" : "paperclip")
                .foregroundStyle(model.attachChart ? Color.accentColor : .secondary)
        }
        .buttonStyle(.plain)
        .disabled(model.chartLabel == nil)
        .help(model.chartLabel.map { "Attach \($0) to your next message only" } ?? "No chart loaded")
    }

    private var analyzeButton: some View {
        Button(action: actions.analyze) { Image(systemName: "wand.and.stars") }
            .buttonStyle(.plain)
            .disabled(!model.canAnalyze)
            .help("Analyze this chart (also /analyze)")
    }
}
