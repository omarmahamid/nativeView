import AgentClient
import SwiftUI

struct AgentComposer: View {
    @Environment(AppModel.self) private var model
    @State private var height: CGFloat = 20
    @State private var slashIndex = 0
    @State private var dismissedFor: String?

    private static let lineHeight: CGFloat = 20

    var body: some View {
        @Bindable var agent = model.agent
        let session = agent.session
        let enabled = session.phase == .ready || session.phase == .running
        let entries = slashEntries
        VStack(alignment: .leading, spacing: 6) {
            if !entries.isEmpty {
                SlashMenuView(entries: entries, selection: min(slashIndex, entries.count - 1), onPick: accept)
            }
            HStack(alignment: .top, spacing: 8) {
                Text(">")
                    .font(.system(size: 12.5, design: .monospaced).weight(.bold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.top, 2)
                ComposerTextView(
                    text: $agent.composer.draft,
                    height: $height,
                    focusToken: agent.focusToken,
                    placeholder: "Ask anything, or / for commands",
                    onKey: { key, shift in handle(key, shift: shift, entries: entries) }
                )
                .frame(height: min(max(height, Self.lineHeight), Self.lineHeight * 6))
            }
            AgentStatusLine(model: statusLine, actions: actions)
        }
        .disabled(!enabled)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .onChange(of: agent.composer.draft) { slashIndex = 0 }
        .onChange(of: agent.session.pendingPermission?.id) { agent.requestFocus() }
    }

    private var slashEntries: [SlashEntry] {
        let draft = model.agent.composer.draft
        guard dismissedFor != draft else { return [] }
        return SlashMenu.entries(for: draft, commands: model.agent.session.facts.commands, clientCommandsAvailable: model.agentChartLabel != nil)
    }

    private var statusLine: StatusLineModel {
        let facts = model.agent.session.facts
        return StatusLineModel(
            menus: [facts.model, facts.effort, facts.mode].compactMap { $0 },
            more: facts.more,
            usage: facts.usage?.label,
            chartLabel: model.agentChartLabel,
            attachChart: model.agent.composer.attachChart,
            canAnalyze: model.agentChartLabel != nil
        )
    }

    private var actions: StatusLineActions {
        StatusLineActions(
            choose: { menu, value in model.agent.session.choose(menu, value: value) },
            toggle: { model.agent.session.toggle($0) },
            setAttach: { model.agent.composer.attachChart = $0 },
            analyze: { model.analyzeChartWithAgent() }
        )
    }

    private func accept(_ entry: SlashEntry) {
        switch entry.source {
        case .client(.analyzeChart):
            model.agent.composer.draft = ""
            model.analyzeChartWithAgent()
        case .agent:
            model.agent.composer.draft = entry.completion
        }
        model.agent.requestFocus()
    }

    private func handle(_ key: ComposerKey, shift: Bool, entries: [SlashEntry]) -> ComposerAction {
        let agent = model.agent
        let session = agent.session
        let context = ComposerContext(
            draftIsEmpty: agent.composer.draft.isEmpty,
            running: session.phase == .running,
            permissionPending: session.pendingPermission != nil,
            menuOpen: !entries.isEmpty,
            recalling: agent.composer.isRecalling
        )
        let action = ComposerKeys.action(for: key, shift: shift, in: context)
        switch action {
        case .send: model.submitToAgent()
        case .answerAllow:
            if let id = session.pendingPermission?.allowChoice?.optionId { session.answerPermission(optionId: id) }
        case .answerReject:
            if let id = session.pendingPermission?.rejectChoice?.optionId { session.answerPermission(optionId: id) } else { session.denyPermission() }
        case .cancelTurn: agent.cancelTurn()
        case .recallPrevious: agent.composer.recallPrevious()
        case .recallNext: agent.composer.recallNext()
        case .menuPrevious: slashIndex = max(slashIndex - 1, 0)
        case .menuNext: slashIndex = min(slashIndex + 1, entries.count - 1)
        case .menuAccept: accept(entries[min(slashIndex, entries.count - 1)])
        case .menuDismiss: dismissedFor = agent.composer.draft
        case .insertNewline, .passThrough: break
        }
        return action
    }
}
