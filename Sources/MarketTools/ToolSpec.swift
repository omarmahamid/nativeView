import Foundation

public enum ArgumentName: String, Sendable, Hashable {
    case symbol, interval, limit, direction, price, id
    case includeIndicators = "include_indicators"
}

public enum ToolLimits {
    public static let bars = 1...300
    public static let defaultBars = 120
    public static let indicatorBars = 300
}

public struct ToolParameter: Sendable {
    public enum Kind: Sendable {
        case text(allowed: [String]?)
        case integer(range: ClosedRange<Int>, defaultValue: Int)
        case number(above: Double)
        case flag(defaultValue: Bool)
    }

    public let name: ArgumentName
    public let kind: Kind
    public let summary: String
    public let required: Bool

    public var schema: ToolJSON {
        var fields: [String: ToolJSON] = ["description": .string(summary)]
        switch kind {
        case .text(let allowed):
            fields["type"] = "string"
            if let allowed { fields["enum"] = .array(allowed.map(ToolJSON.string)) }
        case .integer(let range, let defaultValue):
            fields["type"] = "integer"
            fields["minimum"] = .number(Double(range.lowerBound))
            fields["maximum"] = .number(Double(range.upperBound))
            fields["default"] = .number(Double(defaultValue))
        case .number(let above):
            fields["type"] = "number"
            fields["exclusiveMinimum"] = .number(above)
        case .flag(let defaultValue):
            fields["type"] = "boolean"
            fields["default"] = .bool(defaultValue)
        }
        return .object(fields)
    }
}

public struct ToolSpec: Sendable {
    public let name: ToolName
    public let description: String
    public let readOnly: Bool
    public let parameters: [ToolParameter]

    public var inputSchema: ToolJSON {
        let properties = Dictionary(uniqueKeysWithValues: parameters.map { ($0.name.rawValue, $0.schema) })
        let required = parameters.filter(\.required).map { ToolJSON.string($0.name.rawValue) }
        return ["type": "object", "properties": .object(properties), "required": .array(required)]
    }
}
