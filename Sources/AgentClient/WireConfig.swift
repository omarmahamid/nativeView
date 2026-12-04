import Foundation

public enum ConfigCategory: String, LenientToken {
    case mode, model
    case modelConfig = "model_config"
    case thoughtLevel = "thought_level"
    case other

    static var fallback: ConfigCategory { .other }
}

public struct ConfigChoice: Sendable, Hashable, Identifiable {
    public let value: String
    public let name: String
    public let description: String?
    public let group: String?

    public var id: String { value }

    public init(value: String, name: String, description: String? = nil, group: String? = nil) {
        self.value = value
        self.name = name
        self.description = description
        self.group = group
    }
}

public enum ConfigOptionKind: Sendable, Hashable {
    case select(current: String, choices: [ConfigChoice])
    case toggle(Bool)
    case unknown(String)
}

public struct ConfigOption: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let description: String?
    public let category: ConfigCategory
    public let kind: ConfigOptionKind

    public init(id: String, name: String, description: String? = nil, category: ConfigCategory = .other, kind: ConfigOptionKind) {
        self.id = id
        self.name = name
        self.description = description
        self.category = category
        self.kind = kind
    }

    public func selecting(_ value: String) -> ConfigOption {
        switch kind {
        case .select(_, let choices): ConfigOption(id: id, name: name, description: description, category: category, kind: .select(current: value, choices: choices))
        case .toggle: ConfigOption(id: id, name: name, description: description, category: category, kind: .toggle(value == "true"))
        case .unknown: self
        }
    }
}

extension ConfigOption: Decodable {
    private enum Key: String, CodingKey {
        case id, name, description, category, type, currentValue, options
    }

    private enum ChoiceKey: String, CodingKey {
        case value, name, description, options
    }

    private struct RawChoice: Decodable {
        let value: String
        let name: String
        let description: String?

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: ChoiceKey.self)
            value = try container.decode(String.self, forKey: .value)
            name = try container.decode(String.self, forKey: .name)
            description = container.text(forKey: .description)
        }
    }

    private struct RawGroup: Decodable {
        let name: String
        let options: [RawChoice]

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: ChoiceKey.self)
            name = try container.decode(String.self, forKey: .name)
            options = container.lossy(RawChoice.self, forKey: .options)
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = container.text(forKey: .description)
        category = (try? container.decodeIfPresent(ConfigCategory.self, forKey: .category)) ?? .other
        let type = container.text(forKey: .type) ?? ""
        switch type {
        case "select":
            if let current = container.text(forKey: .currentValue) {
                kind = .select(current: current, choices: Self.choices(in: container))
            } else {
                kind = .unknown(type)
            }
        case "boolean":
            if let on = try? container.decode(Bool.self, forKey: .currentValue) {
                kind = .toggle(on)
            } else {
                kind = .unknown(type)
            }
        default:
            kind = .unknown(type)
        }
    }

    private static func choices(in container: KeyedDecodingContainer<Key>) -> [ConfigChoice] {
        let flat = container.lossy(RawChoice.self, forKey: .options)
        if !flat.isEmpty {
            return flat.map { ConfigChoice(value: $0.value, name: $0.name, description: $0.description) }
        }
        return container.lossy(RawGroup.self, forKey: .options).flatMap { group in
            group.options.map { ConfigChoice(value: $0.value, name: $0.name, description: $0.description, group: group.name) }
        }
    }
}
