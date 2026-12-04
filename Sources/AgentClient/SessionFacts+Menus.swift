import Foundation

public struct ChoiceMenu: Sendable, Equatable, Identifiable {
    public let target: ChoiceTarget
    public let category: ConfigCategory?
    public let title: String
    public let choices: [ConfigChoice]
    public let selected: String
    public let isPending: Bool

    public var id: ChoiceTarget { target }

    public init(target: ChoiceTarget, category: ConfigCategory?, title: String, choices: [ConfigChoice], selected: String, isPending: Bool) {
        self.target = target
        self.category = category
        self.title = title
        self.choices = choices
        self.selected = selected
        self.isPending = isPending
    }

    public var selectedName: String {
        choices.first { $0.value == selected }?.name ?? selected
    }
}

public struct ToggleControl: Sendable, Equatable, Identifiable {
    public let optionId: String
    public let title: String
    public let isOn: Bool
    public let isPending: Bool

    public var id: String { optionId }
}

public enum MoreControl: Sendable, Equatable, Identifiable {
    case choice(ChoiceMenu)
    case toggle(ToggleControl)

    public var id: String {
        switch self {
        case .choice(let menu): "choice:\(menu.title):\(menu.target)"
        case .toggle(let toggle): "toggle:\(toggle.optionId)"
        }
    }
}

extension SessionFacts {
    public var model: ChoiceMenu? { primary(.model) }
    public var effort: ChoiceMenu? { primary(.thoughtLevel) }
    public var mode: ChoiceMenu? { primary(.mode) ?? legacyMode }

    public func menu(for category: ConfigCategory) -> ChoiceMenu? {
        switch category {
        case .model: model
        case .thoughtLevel: effort
        case .mode: mode
        case .modelConfig, .other: nil
        }
    }

    public var more: [MoreControl] {
        let claimed = Set([model, effort, mode].compactMap { menu -> String? in
            if case .option(let id)? = menu?.target { return id }
            return nil
        })
        return options.compactMap { option in
            guard !claimed.contains(option.id) else { return nil }
            switch option.kind {
            case .select: return choiceMenu(option, category: nil).map(MoreControl.choice)
            case .toggle(let on):
                let requested = pending[.option(option.id)]
                return .toggle(ToggleControl(optionId: option.id, title: option.name, isOn: requested.map { $0 == "true" } ?? on, isPending: requested != nil))
            case .unknown: return nil
            }
        }
    }

    public func isToggle(_ optionId: String) -> Bool {
        if case .toggle? = options.first(where: { $0.id == optionId })?.kind { return true }
        return false
    }

    private func primary(_ category: ConfigCategory) -> ChoiceMenu? {
        for option in options where option.category == category {
            if case .select = option.kind { return choiceMenu(option, category: category) }
        }
        return nil
    }

    private func choiceMenu(_ option: ConfigOption, category: ConfigCategory?) -> ChoiceMenu? {
        guard case .select(let current, let choices) = option.kind, !choices.isEmpty else { return nil }
        let requested = pending[.option(option.id)]
        return ChoiceMenu(target: .option(option.id), category: category, title: option.name, choices: choices, selected: requested ?? current, isPending: requested != nil)
    }

    private var legacyMode: ChoiceMenu? {
        guard let modes, !modes.available.isEmpty else { return nil }
        let requested = pending[.legacyMode]
        let choices = modes.available.map { ConfigChoice(value: $0.id, name: $0.name, description: $0.description) }
        return ChoiceMenu(target: .legacyMode, category: .mode, title: "Mode", choices: choices, selected: requested ?? modes.current, isPending: requested != nil)
    }
}

public struct RememberedChoices: Sendable, Equatable, Codable {
    public private(set) var values: [String: String]

    public init(values: [String: String] = [:]) {
        self.values = values
    }

    public static let categories: [ConfigCategory] = [.model, .thoughtLevel, .mode]

    public mutating func remember(_ category: ConfigCategory, _ value: String) {
        guard Self.categories.contains(category) else { return }
        values[category.rawValue] = value
    }

    public func restoreStep(for category: ConfigCategory, in facts: SessionFacts) -> (target: ChoiceTarget, value: String)? {
        guard let menu = facts.menu(for: category), let wanted = values[category.rawValue] else { return nil }
        guard menu.choices.contains(where: { $0.value == wanted }), menu.selected != wanted else { return nil }
        return (menu.target, wanted)
    }
}

extension ChoiceMenu {
    public var sections: [(title: String?, choices: [ConfigChoice])] {
        var result: [(title: String?, choices: [ConfigChoice])] = []
        for choice in choices {
            if let last = result.indices.last, result[last].title == choice.group {
                result[last].choices.append(choice)
            } else {
                result.append((choice.group, [choice]))
            }
        }
        return result
    }
}

extension ContextUsage {
    public var fraction: Double {
        size > 0 ? min(Double(used) / Double(size), 1) : 0
    }

    public var label: String {
        let percent = Int((fraction * 100).rounded())
        var text = "\(Self.compact(used)) / \(Self.compact(size)) (\(percent)%)"
        if let cost { text += " · " + Self.money(cost, currency: currency) }
        return text
    }

    static func compact(_ count: Int) -> String {
        switch count {
        case ..<1000: return String(count)
        case ..<10_000: return String(format: "%.1fk", Double(count) / 1000)
        case ..<1_000_000: return "\(count / 1000)k"
        default: return String(format: "%.1fM", Double(count) / 1_000_000)
        }
    }

    static func money(_ amount: Double, currency: String?) -> String {
        guard let currency, currency != "USD" else { return String(format: "$%.2f", amount) }
        return String(format: "%.2f %@", amount, currency)
    }
}
