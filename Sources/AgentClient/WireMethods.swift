import Foundation

public struct Implementation: Codable, Sendable, Hashable {
    public let name: String
    public let title: String?
    public let version: String

    public init(name: String, title: String? = nil, version: String) {
        self.name = name
        self.title = title
        self.version = version
    }

    public var displayName: String { title ?? name }
}

public struct AuthMethod: Decodable, Sendable, Hashable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    private enum Key: String, CodingKey {
        case id, name
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let id = try? container.decodeIfPresent(String.self, forKey: .id)
        let name = try? container.decodeIfPresent(String.self, forKey: .name)
        guard let label = name ?? id else { throw DecodingError.dataCorruptedError(forKey: .name, in: container, debugDescription: "auth method has neither id nor name") }
        self.id = id ?? label
        self.name = label
    }
}

public struct AgentCapabilities: Sendable, Hashable {
    public let embeddedContext: Bool
    public let loadSession: Bool
    public let listSessions: Bool
    public let resumeSession: Bool

    public init(embeddedContext: Bool, loadSession: Bool, listSessions: Bool = false, resumeSession: Bool = false) {
        self.embeddedContext = embeddedContext
        self.loadSession = loadSession
        self.listSessions = listSessions
        self.resumeSession = resumeSession
    }

    public static let none = AgentCapabilities(embeddedContext: false, loadSession: false)

    public var canReopenSessions: Bool { listSessions && (loadSession || resumeSession) }
}

extension AgentCapabilities: Decodable {
    private enum Key: String, CodingKey {
        case promptCapabilities, loadSession, sessionCapabilities
    }

    private enum PromptKey: String, CodingKey {
        case embeddedContext
    }

    private enum SessionKey: String, CodingKey {
        case list, resume
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        loadSession = (try? container.decodeIfPresent(Bool.self, forKey: .loadSession)) ?? false
        let prompt = try? container.nestedContainer(keyedBy: PromptKey.self, forKey: .promptCapabilities)
        embeddedContext = (try? prompt?.decodeIfPresent(Bool.self, forKey: .embeddedContext)) ?? false
        let sessions = try? container.nestedContainer(keyedBy: SessionKey.self, forKey: .sessionCapabilities)
        listSessions = Self.advertises(sessions, .list)
        resumeSession = Self.advertises(sessions, .resume)
    }

    private static func advertises(_ container: KeyedDecodingContainer<SessionKey>?, _ key: SessionKey) -> Bool {
        guard let container, container.contains(key) else { return false }
        return !((try? container.decodeNil(forKey: key)) ?? true)
    }
}

struct InitializeParams: Encodable {
    struct FileSystem: Encodable {
        let readTextFile = false
        let writeTextFile = false
    }

    struct Capabilities: Encodable {
        let fs = FileSystem()
        let terminal = false
    }

    let protocolVersion = 1
    let clientCapabilities = Capabilities()
    let clientInfo: Implementation
}

public struct InitializeResult: Decodable, Sendable {
    public let protocolVersion: Int
    public let agentCapabilities: AgentCapabilities
    public let authMethods: [AuthMethod]
    public let agentInfo: Implementation?

    private enum Key: String, CodingKey {
        case protocolVersion, agentCapabilities, authMethods, agentInfo
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        protocolVersion = try container.decode(Int.self, forKey: .protocolVersion)
        agentCapabilities = (try? container.decodeIfPresent(AgentCapabilities.self, forKey: .agentCapabilities)) ?? .none
        authMethods = (try? container.decodeIfPresent([AuthMethod].self, forKey: .authMethods)) ?? []
        agentInfo = try? container.decodeIfPresent(Implementation.self, forKey: .agentInfo)
    }
}

public struct EnvVariable: Codable, Sendable, Hashable {
    public let name: String
    public let value: String

    public init(name: String, value: String) {
        self.name = name
        self.value = value
    }
}

public struct McpServerConfig: Codable, Sendable, Hashable {
    public let name: String
    public let command: String
    public let args: [String]
    public let env: [EnvVariable]

    public init(name: String, command: String, args: [String] = [], env: [EnvVariable] = []) {
        self.name = name
        self.command = command
        self.args = args
        self.env = env
    }
}

struct NewSessionParams: Encodable {
    let cwd: String
    let mcpServers: [McpServerConfig]
}

struct PromptParams: Encodable {
    let sessionId: String
    let prompt: [ContentBlock]
}

public enum StopReason: String, LenientToken {
    case endTurn = "end_turn"
    case maxTokens = "max_tokens"
    case maxTurnRequests = "max_turn_requests"
    case refusal, cancelled, unknown

    static var fallback: StopReason { .unknown }
}

public struct PromptResult: Decodable, Sendable {
    public let stopReason: StopReason
}

public enum PermissionOptionKind: String, LenientToken {
    case allowOnce = "allow_once"
    case allowAlways = "allow_always"
    case rejectOnce = "reject_once"
    case rejectAlways = "reject_always"
    case other

    static var fallback: PermissionOptionKind { .other }

    public var isAllow: Bool { self == .allowOnce || self == .allowAlways }
    public var isReject: Bool { self == .rejectOnce || self == .rejectAlways }
}

public struct PermissionOption: Decodable, Sendable, Hashable {
    public let optionId: String
    public let name: String
    public let kind: PermissionOptionKind

    public init(optionId: String, name: String, kind: PermissionOptionKind) {
        self.optionId = optionId
        self.name = name
        self.kind = kind
    }
}

public struct PermissionRequest: Decodable, Sendable {
    public let sessionId: String
    public let toolCall: ToolCallUpdate
    public let options: [PermissionOption]
}
