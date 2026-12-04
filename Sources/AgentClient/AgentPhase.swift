import Foundation

public enum AgentPhase: Sendable, Equatable {
    case stopped
    case starting
    case loading
    case ready
    case running
    case failed(String)
    case needsLogin(String)

    public var isActive: Bool {
        switch self {
        case .starting, .loading, .ready, .running: true
        case .stopped, .failed, .needsLogin: false
        }
    }
}

public struct PermissionPrompt: Identifiable, Sendable, Equatable {
    public let id: RequestID
    public let toolCallId: String?
    public let title: String
    public let kind: ToolKind?
    public let input: JSONValue?
    public let options: [PermissionOption]

    public init(id: RequestID, toolCallId: String? = nil, title: String, kind: ToolKind?, input: JSONValue?, options: [PermissionOption]) {
        self.id = id
        self.toolCallId = toolCallId
        self.title = title
        self.kind = kind
        self.input = input
        self.options = options
    }

    public var denial: PermissionOption? {
        options.first { $0.kind == .rejectOnce } ?? options.first { $0.kind == .rejectAlways }
    }
}

enum AgentMessages {
    static func login(methods: [AuthMethod]) -> String {
        let names = methods.map(\.name)
        let available = names.isEmpty ? "" : " Available sign-in methods: \(names.joined(separator: ", "))."
        return "Claude is not signed in. Run `claude /login` in Terminal, then press Retry.\(available)"
    }

    static func stop(_ reason: StopReason) -> String? {
        switch reason {
        case .endTurn: nil
        case .cancelled: "The turn was cancelled."
        case .refusal: "The agent refused this request."
        case .maxTokens: "The agent stopped because it reached its token limit."
        case .maxTurnRequests: "The agent stopped because it reached its turn limit."
        case .unknown: "The agent stopped for an unrecognised reason."
        }
    }

    static func exit(status: Int32) -> String {
        "The agent process exited (status \(status))."
    }
}
