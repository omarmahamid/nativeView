import AgentClient
import AppKit
import MarketCore
import MarketTools
import Observation

@MainActor
@Observable
final class AgentController {
    private(set) var tabs: SessionTabs
    private(set) var focusToken = 0

    @ObservationIgnored private var runtimes: [UUID: AgentTab] = [:]
    @ObservationIgnored private let workspace = AgentWorkspace.standard().root

    init() {
        tabs = AgentPreferences.tabs(in: workspace)
        AgentPreferences.save(tabs, in: workspace)
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.terminateAll() }
        }
    }

    var selectedTab: AgentTab {
        runtime(tabs.selected)
    }

    var session: AgentSession {
        selectedTab.session
    }

    var composer: ComposerState {
        get { selectedTab.composer }
        set { selectedTab.composer = newValue }
    }

    func runtime(_ id: UUID) -> AgentTab {
        if let existing = runtimes[id] { return existing }
        let tab = AgentTab(id: id)
        wire(tab)
        runtimes[id] = tab
        return tab
    }

    func title(of tab: SessionTab) -> String {
        runtime(tab.id).session.title ?? tab.title ?? "New session"
    }

    func start() {
        start(tabs.selected)
    }

    func connectSelectedIfNeeded() {
        connectIfNeeded(tabs.selected)
    }

    func select(_ id: UUID) {
        update { $0.select(id) }
        connectIfNeeded(id)
        requestFocus()
    }

    func newSession() {
        update { $0.add() }
        start(tabs.selected)
    }

    func open(_ summary: SessionSummary) {
        let known = tabs.tab(holding: summary.sessionId) != nil
        update { $0.add(sessionID: summary.sessionId, title: summary.title) }
        if known { connectIfNeeded(tabs.selected) } else { start(tabs.selected) }
        requestFocus()
    }

    func close(_ id: UUID) {
        runtimes.removeValue(forKey: id)?.session.stop()
        update { $0.close(id) }
        connectIfNeeded(tabs.selected)
    }

    func cancelTurn() {
        let tab = selectedTab
        let dropped = tab.session.cancel()
        if !dropped.isEmpty { tab.composer.restore(dropped.joined(separator: "\n")) }
    }

    func requestFocus() {
        focusToken += 1
    }

    private func connectIfNeeded(_ id: UUID) {
        guard tabs.tab(id)?.sessionID != nil, runtime(id).session.phase == .stopped else { return }
        start(id)
    }

    private func start(_ id: UUID) {
        let session = runtime(id).session
        try? AgentWorkspace(root: workspace).prepare()
        let server = McpBinary.serverConfig(socketPath: ToolSocketPath.resolved())
        let notice = server == nil ? "The market data tools are unavailable: \(McpBinary.name) was not found at \(McpBinary.path). Build the app with Scripts/bundle.sh." : nil
        session.start(command: AgentSettings.command, workspace: workspace, mcpServers: server.map { [$0] } ?? [], notice: notice, remembered: AgentPreferences.remembered(), resume: tabs.tab(id)?.sessionID)
        requestFocus()
    }

    private func wire(_ tab: AgentTab) {
        let id = tab.id
        tab.session.onRemember = { AgentPreferences.save($0) }
        tab.session.onSessionUsed = { [weak self] sessionID in
            self?.update { $0.bind(id, to: sessionID) }
        }
        trackTitle(of: tab)
    }

    private func trackTitle(of tab: AgentTab) {
        let id = tab.id
        withObservationTracking {
            _ = tab.session.title
        } onChange: { [weak self, weak tab] in
            Task { @MainActor in
                guard let self, let tab, self.runtimes[id] === tab else { return }
                if let title = tab.session.title, self.tabs.tab(id)?.title != title { self.update { $0.retitle(id, to: title) } }
                self.trackTitle(of: tab)
            }
        }
    }

    private func update(_ change: (inout SessionTabs) -> Void) {
        var next = tabs
        change(&next)
        guard next != tabs else { return }
        tabs = next
        AgentPreferences.save(next, in: workspace)
    }

    private func terminateAll() {
        runtimes.values.forEach { $0.session.terminateNow() }
    }
}
