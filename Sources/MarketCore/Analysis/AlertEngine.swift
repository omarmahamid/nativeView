import Foundation

public enum AlertDirection: String, Codable, Sendable, CaseIterable, Hashable {
    case above, below
}

extension AlertDirection {
    public static func automatic(target: Double, last: Double) -> AlertDirection {
        target >= last ? .above : .below
    }
}

public enum AlertState: Codable, Sendable, Equatable {
    case armed
    case fired(at: Date)
}

public struct AlertRule: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let symbol: Symbol
    public let direction: AlertDirection
    public let price: Double
    public var state: AlertState

    public init(id: UUID = UUID(), symbol: Symbol, direction: AlertDirection, price: Double, state: AlertState = .armed) {
        self.id = id
        self.symbol = symbol
        self.direction = direction
        self.price = price
        self.state = state
    }

    func isTriggered(by quote: Quote) -> Bool {
        guard symbol == quote.symbol, state == .armed else { return false }
        switch direction {
        case .above: return quote.price >= price
        case .below: return quote.price <= price
        }
    }
}

public struct AlertEvaluation: Sendable, Equatable {
    public let rules: [AlertRule]
    public let fired: [AlertRule]
}

public enum AlertEngine {
    public static func evaluate(_ rules: [AlertRule], quote: Quote) -> AlertEvaluation {
        var updated = rules
        var fired: [AlertRule] = []
        for index in updated.indices where updated[index].isTriggered(by: quote) {
            updated[index].state = .fired(at: quote.time)
            fired.append(updated[index])
        }
        return AlertEvaluation(rules: updated, fired: fired)
    }
}
