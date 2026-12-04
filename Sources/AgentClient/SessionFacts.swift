import Foundation

public enum ChoiceTarget: Sendable, Hashable {
    case option(String)
    case legacyMode
}

public struct SessionFacts: Sendable, Equatable {
    public enum Event: Sendable, Equatable {
        case setup(SessionSetup)
        case update(SessionUpdate)
        case choosing(ChoiceTarget, value: String)
        case settled(ChoiceTarget, options: [ConfigOption]?)
        case failed(ChoiceTarget)
        case history([SessionSummary])
        case reset
    }

    public private(set) var options: [ConfigOption] = []
    public private(set) var modes: ModeState?
    public private(set) var commands: [AgentCommand] = []
    public private(set) var title: String?
    public private(set) var usage: ContextUsage?
    public private(set) var history: [SessionSummary] = []
    public private(set) var pending: [ChoiceTarget: String] = [:]

    public init() {}

    public mutating func apply(_ event: Event) {
        switch event {
        case .setup(let setup):
            options = setup.configOptions
            modes = setup.modes
            pending = [:]
            syncMode()
        case .update(let update):
            apply(update)
        case .choosing(let target, let value):
            pending[target] = value
        case .settled(let target, let reported):
            settle(target, reported: reported)
        case .failed(let target):
            pending[target] = nil
        case .history(let sessions):
            history = sessions
        case .reset:
            self = SessionFacts(history: history)
        }
    }

    private init(history: [SessionSummary]) {
        self.history = history
    }

    private mutating func apply(_ update: SessionUpdate) {
        switch update {
        case .configOptions(let list):
            options = list
            reconcilePending()
            syncMode()
        case .currentMode(let id):
            adoptMode(id)
        case .availableCommands(let list):
            commands = list
        case .sessionInfo(let title):
            if let title, !title.isEmpty { self.title = title }
        case .usage(let value):
            usage = value
        case .userMessage, .agentMessage, .agentThought, .toolCall, .toolCallUpdate, .plan, .notice, .unknown:
            break
        }
    }

    private mutating func settle(_ target: ChoiceTarget, reported: [ConfigOption]?) {
        let requested = pending[target]
        pending[target] = nil
        if let reported {
            options = reported
            syncMode()
            return
        }
        guard let requested else { return }
        switch target {
        case .legacyMode:
            adoptMode(requested)
        case .option(let id):
            options = options.map { $0.id == id ? $0.selecting(requested) : $0 }
            syncMode()
        }
    }

    private mutating func adoptMode(_ id: String) {
        modes?.current = id
        pending[.legacyMode] = nil
        for option in options where option.category == .mode {
            if case .select(_, let choices) = option.kind, choices.contains(where: { $0.value == id }) {
                options = options.map { $0.id == option.id ? $0.selecting(id) : $0 }
                pending[.option(option.id)] = nil
            }
        }
    }

    private mutating func syncMode() {
        guard modes != nil else { return }
        for option in options where option.category == .mode {
            if case .select(let current, let choices) = option.kind, choices.contains(where: { $0.value == current }) {
                modes?.current = current
                return
            }
        }
    }

    private mutating func reconcilePending() {
        for (target, value) in pending {
            guard case .option(let id) = target else { continue }
            guard let option = options.first(where: { $0.id == id }) else {
                pending[target] = nil
                continue
            }
            if Self.currentValue(of: option) == value { pending[target] = nil }
        }
    }

    static func currentValue(of option: ConfigOption) -> String? {
        switch option.kind {
        case .select(let current, _): current
        case .toggle(let on): on ? "true" : "false"
        case .unknown: nil
        }
    }
}
