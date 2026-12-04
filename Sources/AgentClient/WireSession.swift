import Foundation

public struct SessionMode: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let description: String?

    public init(id: String, name: String, description: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
    }
}

extension SessionMode: Decodable {
    private enum Key: String, CodingKey {
        case id, name, description
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = container.text(forKey: .description)
    }
}

public struct ModeState: Sendable, Hashable {
    public var current: String
    public let available: [SessionMode]

    public init(current: String, available: [SessionMode]) {
        self.current = current
        self.available = available
    }
}

extension ModeState: Decodable {
    private enum Key: String, CodingKey {
        case currentModeId, availableModes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        current = try container.decode(String.self, forKey: .currentModeId)
        available = container.lossy(SessionMode.self, forKey: .availableModes)
    }
}

public struct SessionSetup: Sendable, Equatable {
    public let modes: ModeState?
    public let configOptions: [ConfigOption]

    public static let empty = SessionSetup(modes: nil, configOptions: [])

    public init(modes: ModeState?, configOptions: [ConfigOption]) {
        self.modes = modes
        self.configOptions = configOptions
    }
}

extension SessionSetup: Decodable {
    private enum Key: String, CodingKey {
        case modes, configOptions
    }

    public init(from decoder: any Decoder) throws {
        guard let container = try? decoder.container(keyedBy: Key.self) else {
            self = .empty
            return
        }
        modes = try? container.decodeIfPresent(ModeState.self, forKey: .modes)
        configOptions = container.lossy(ConfigOption.self, forKey: .configOptions)
    }
}

public struct NewSessionResult: Decodable, Sendable {
    public let sessionId: String
    public let setup: SessionSetup

    private enum Key: String, CodingKey {
        case sessionId
    }

    public init(from decoder: any Decoder) throws {
        sessionId = try decoder.container(keyedBy: Key.self).decode(String.self, forKey: .sessionId)
        setup = try SessionSetup(from: decoder)
    }
}

public struct AgentCommand: Sendable, Hashable, Identifiable {
    public let name: String
    public let description: String
    public let hint: String?

    public var id: String { name }

    public init(name: String, description: String = "", hint: String? = nil) {
        self.name = name
        self.description = description
        self.hint = hint
    }
}

extension AgentCommand: Decodable {
    private enum Key: String, CodingKey {
        case name, description, input
    }

    private enum InputKey: String, CodingKey {
        case hint
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        name = try container.decode(String.self, forKey: .name)
        description = container.text(forKey: .description) ?? ""
        let input = try? container.nestedContainer(keyedBy: InputKey.self, forKey: .input)
        hint = input?.text(forKey: .hint)
    }
}

public struct ContextUsage: Sendable, Hashable {
    public let used: Int
    public let size: Int
    public let cost: Double?
    public let currency: String?

    public init(used: Int, size: Int, cost: Double? = nil, currency: String? = nil) {
        self.used = used
        self.size = size
        self.cost = cost
        self.currency = currency
    }
}

extension ContextUsage: Decodable {
    private enum Key: String, CodingKey {
        case used, size, cost
    }

    private enum CostKey: String, CodingKey {
        case amount, currency
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        used = try Self.count(container, .used)
        size = try Self.count(container, .size)
        let cost = try? container.nestedContainer(keyedBy: CostKey.self, forKey: .cost)
        self.cost = try? cost?.decodeIfPresent(Double.self, forKey: .amount)
        currency = cost?.text(forKey: .currency)
    }

    private static func count(_ container: KeyedDecodingContainer<Key>, _ key: Key) throws -> Int {
        let value = try container.decode(Double.self, forKey: key)
        guard value.isFinite, value >= 0, value < 1e15 else {
            throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "count out of range")
        }
        return Int(value)
    }
}

public struct SessionSummary: Sendable, Hashable, Identifiable {
    public let sessionId: String
    public let cwd: String
    public let title: String?
    public let updatedAt: Date?

    public var id: String { sessionId }

    public init(sessionId: String, cwd: String, title: String? = nil, updatedAt: Date? = nil) {
        self.sessionId = sessionId
        self.cwd = cwd
        self.title = title
        self.updatedAt = updatedAt
    }
}

extension SessionSummary: Decodable {
    private enum Key: String, CodingKey {
        case sessionId, cwd, title, updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        sessionId = try container.decode(String.self, forKey: .sessionId)
        cwd = container.text(forKey: .cwd) ?? ""
        title = container.text(forKey: .title)
        updatedAt = container.text(forKey: .updatedAt).flatMap(Self.date)
    }

    private static func date(_ text: String) -> Date? {
        if let precise = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return precise }
        return try? Date(text, strategy: Date.ISO8601FormatStyle())
    }
}

public struct SessionList: Decodable, Sendable {
    public let sessions: [SessionSummary]

    private enum Key: String, CodingKey {
        case sessions
    }

    public init(from decoder: any Decoder) throws {
        sessions = try decoder.container(keyedBy: Key.self).lossy(SessionSummary.self, forKey: .sessions)
    }
}

public struct ConfigChange: Decodable, Sendable {
    public let configOptions: [ConfigOption]?

    private enum Key: String, CodingKey {
        case configOptions
    }

    public init(from decoder: any Decoder) throws {
        guard let container = try? decoder.container(keyedBy: Key.self), container.contains(.configOptions) else {
            configOptions = nil
            return
        }
        configOptions = container.lossy(ConfigOption.self, forKey: .configOptions)
    }
}
