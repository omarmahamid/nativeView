import Foundation
import Observation

public struct QueuedPrompt: Sendable, Equatable {
    public let blocks: [ContentBlock]
    public let display: String
    public let attachment: String?
}

@MainActor
@Observable
public final class AgentSession {
    public internal(set) var phase = AgentPhase.stopped
    public internal(set) var transcript = Transcript()
    public internal(set) var facts = SessionFacts()
    public internal(set) var capabilities = AgentCapabilities.none
    public internal(set) var agentInfo: Implementation?
    public internal(set) var stderrTail: [String] = []
    public internal(set) var droppedMessages = 0
    public internal(set) var processID: Int32?
    public internal(set) var queue: [QueuedPrompt] = []
    public internal(set) var sessionID: String?
    public internal(set) var remembered = RememberedChoices()
    var permissions: [PermissionPrompt] = []

    @ObservationIgnored var launch: Launch?
    @ObservationIgnored var process: AgentProcess?
    @ObservationIgnored var connection: AgentConnection?
    @ObservationIgnored var tasks: [Task<Void, Never>] = []
    @ObservationIgnored var barriers: [UUID: CheckedContinuation<Void, Never>] = [:]
    @ObservationIgnored var authMethods: [AuthMethod] = []
    @ObservationIgnored var generation = 0
    @ObservationIgnored var cancelling = false
    @ObservationIgnored public var onSessionUsed: (@MainActor (String) -> Void)?
    @ObservationIgnored public var onRemember: (@MainActor (RememberedChoices) -> Void)?

    struct Launch {
        let command: String
        let workspace: URL
        let mcpServers: [McpServerConfig]
        let notice: String?
    }

    public init() {}

    public var supportsEmbeddedContext: Bool {
        capabilities.embeddedContext
    }

    public var pendingPermission: PermissionPrompt? {
        permissions.first
    }

    public var title: String? {
        if let title = facts.title { return title }
        guard let prompt = transcript.firstPrompt else { return nil }
        let line = prompt.split(whereSeparator: \.isNewline).first.map(String.init) ?? prompt
        return line.count > 60 ? String(line.prefix(60)) + "…" : line
    }

    public func start(command: String, workspace: URL, mcpServers: [McpServerConfig], notice: String? = nil, remembered: RememberedChoices = RememberedChoices(), resume: String? = nil) {
        guard !phase.isActive else { return }
        launch = Launch(command: command, workspace: workspace, mcpServers: mcpServers, notice: notice)
        self.remembered = remembered
        begin(resume: resume)
    }

    public func newSession() {
        guard launch != nil else { return }
        begin(resume: nil)
    }

    public func open(_ summary: SessionSummary) {
        guard launch != nil, capabilities.canReopenSessions, phase == .ready, summary.sessionId != sessionID else { return }
        begin(resume: summary.sessionId)
        facts.apply(.update(.sessionInfo(title: summary.title)))
    }

    public func stop() {
        guard phase != .stopped else { return }
        stderrTail = process?.stderrTail ?? stderrTail
        teardown()
        phase = .stopped
    }

    public func terminateNow() {
        process?.killNow()
    }
}
