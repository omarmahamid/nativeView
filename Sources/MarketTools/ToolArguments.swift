import Foundation
import MarketCore

struct ToolArguments {
    private let fields: [String: ToolJSON]

    private static let maxTickerLength = 15

    init(_ json: ToolJSON) throws {
        switch json {
        case .null: fields = [:]
        case .object(let fields): self.fields = fields
        default: throw ToolFailure("Arguments must be a JSON object.")
        }
    }

    func symbol() throws -> Symbol {
        let text = try requiredText(.symbol)
        guard let symbol = Symbol(text.trimmingCharacters(in: .whitespaces)), Self.isPlausible(symbol.ticker) else {
            let venues = Venue.allCases.map(\.rawValue).joined(separator: ", ")
            throw ToolFailure("Invalid symbol '\(text)'. Use VENUE:TICKER with VENUE one of \(venues), for example COINBASE:BTC-USD or US:AAPL.")
        }
        return symbol
    }

    func requiredInterval() throws -> BarInterval {
        try parseInterval(try requiredText(.interval))
    }

    func optionalInterval() throws -> BarInterval? {
        guard let value = fields[ArgumentName.interval.rawValue], value != .null else { return nil }
        guard let text = value.stringValue else { throw ToolFailure(Self.typeMessage(.interval, "a string")) }
        return try parseInterval(text)
    }

    func limit() throws -> Int {
        guard let value = fields[ArgumentName.limit.rawValue], value != .null else { return ToolLimits.defaultBars }
        guard let count = value.intValue, ToolLimits.bars.contains(count) else {
            throw ToolFailure("Argument 'limit' must be an integer from \(ToolLimits.bars.lowerBound) to \(ToolLimits.bars.upperBound).")
        }
        return count
    }

    func flag(_ name: ArgumentName, defaultValue: Bool) throws -> Bool {
        guard let value = fields[name.rawValue], value != .null else { return defaultValue }
        guard let flag = value.boolValue else { throw ToolFailure(Self.typeMessage(name, "true or false")) }
        return flag
    }

    func direction() throws -> AlertDirection {
        let text = try requiredText(.direction)
        guard let direction = AlertDirection(rawValue: text.lowercased()) else {
            throw ToolFailure("Invalid direction '\(text)'. Use above or below.")
        }
        return direction
    }

    func price() throws -> Double {
        guard let value = fields[ArgumentName.price.rawValue], value != .null else { throw Self.missing(.price) }
        guard let price = value.doubleValue, price.isFinite, price > 0 else {
            throw ToolFailure("Argument 'price' must be a number greater than zero.")
        }
        return price
    }

    func identifier() throws -> UUID {
        let text = try requiredText(.id)
        guard let id = UUID(uuidString: text.trimmingCharacters(in: .whitespaces)) else {
            throw ToolFailure("Invalid alert id '\(text)'. Use an id from list_alerts.")
        }
        return id
    }

    private func requiredText(_ name: ArgumentName) throws -> String {
        guard let value = fields[name.rawValue], value != .null else { throw Self.missing(name) }
        guard let text = value.stringValue else { throw ToolFailure(Self.typeMessage(name, "a string")) }
        return text
    }

    private func parseInterval(_ text: String) throws -> BarInterval {
        guard let interval = BarInterval(rawValue: text.lowercased()) else {
            let allowed = BarInterval.allCases.map(\.rawValue).joined(separator: ", ")
            throw ToolFailure("Invalid interval '\(text)'. Use one of \(allowed).")
        }
        return interval
    }

    private static func missing(_ name: ArgumentName) -> ToolFailure {
        ToolFailure("Missing required argument '\(name.rawValue)'.")
    }

    private static func typeMessage(_ name: ArgumentName, _ expected: String) -> String {
        "Argument '\(name.rawValue)' must be \(expected)."
    }

    private static func isPlausible(_ ticker: String) -> Bool {
        ticker.count <= maxTickerLength && ticker.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == ".") }
    }
}
