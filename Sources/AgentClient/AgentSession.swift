import Foundation
import Observation

@MainActor
@Observable
public final class AgentSession {
    public private(set) var phase = AgentPhase.stopped
    public private(set) var transcript = Transcript()
    public private(set) var agentInfo: Implementation?
    public private(set) var stderrTail: [String] = []
    public private(set) var droppedMessages = 0
    public private(set) var supportsEmbeddedContext = false
    public private(set) var processID: Int32?
    private var permissions: [PermissionPrompt] = []

    @ObservationIgnored private var launch: Launch?
    @ObservationIgnored private var process: AgentProcess?
    @ObservationIgnored private var connection: AgentConnection?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var barriers: [UUID: CheckedContinuation<Void, Never>] = [:]
    @ObservationIgnored private var authMethods: [AuthMethod] = []
    @ObservationIgnored private var sessionID: String?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var cancelling = false

    private struct Launch {
        let command: String
        let workspace: URL
        let mcpServers: [McpServerConfig]
        let notice: String?
    }

    public init() {}

    public var pendingPermission: PermissionPrompt? {
        permissions.first
    }

    public func start(command: String, workspace: URL, mcpServers: [McpServerConfig], notice: String? = nil) {
        guard !phase.isActive else { return }
        launch = Launch(command: command, workspace: workspace, mcpServers: mcpServers, notice: notice)
        begin()
    }

    public func newSession() {
        guard launch != nil else { return }
        begin()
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

    public func send(_ blocks: [ContentBlock], display: String) {
        guard phase == .ready, let connection, let sessionID else { return }
        transcript.appendUser(display)
        phase = .running
        cancelling = false
        let generation = generation
        tasks.append(Task {
            await self.runPrompt(generation: generation, connection: connection, sessionID: sessionID, blocks: blocks)
        })
    }

    public func cancel() {
        guard phase == .running, let connection, let sessionID else { return }
        cancelling = true
        let queued = permissions
        permissions = []
        Task {
            try? await connection.notify("session/cancel", ["sessionId": .string(sessionID)])
            for prompt in queued {
                try? await connection.respond(id: prompt.id, result: Self.cancelledOutcome)
            }
        }
    }

    public func answerPermission(optionId: String) {
        guard let prompt = permissions.first, let connection else { return }
        permissions.removeFirst()
        let outcome: JSONValue = ["outcome": ["outcome": "selected", "optionId": .string(optionId)]]
        Task { try? await connection.respond(id: prompt.id, result: outcome) }
    }

    public func denyPermission() {
        guard let prompt = permissions.first, let connection else { return }
        guard let denial = prompt.denial else {
            permissions.removeFirst()
            Task { try? await connection.respond(id: prompt.id, result: Self.cancelledOutcome) }
            return
        }
        answerPermission(optionId: denial.optionId)
    }

    private static let cancelledOutcome: JSONValue = ["outcome": ["outcome": "cancelled"]]

    private func begin() {
        guard let launch else { return }
        teardown()
        transcript = Transcript()
        if let notice = launch.notice { transcript.appendNotice(notice, severity: .warning) }
        agentInfo = nil
        stderrTail = []
        droppedMessages = 0
        supportsEmbeddedContext = false
        sessionID = nil
        phase = .starting
        let generation = generation
        do {
            try FileManager.default.createDirectory(at: launch.workspace, withIntermediateDirectories: true)
            let process = try AgentProcess(command: launch.command, workingDirectory: launch.workspace)
            let connection = AgentConnection(process: process)
            self.process = process
            self.connection = connection
            processID = process.pid
            tasks = [
                Task { await self.handshake(generation: generation, connection: connection, launch: launch) },
                Task { await self.consume(generation: generation, connection: connection, process: process) },
                Task { await self.watchExit(generation: generation, process: process) },
            ]
        } catch {
            phase = .failed("Could not start the agent: \(error)")
        }
    }

    private func teardown() {
        generation += 1
        tasks.forEach { $0.cancel() }
        tasks = []
        process?.terminate()
        process = nil
        connection = nil
        processID = nil
        permissions = []
        cancelling = false
        let waiting = barriers
        barriers = [:]
        waiting.values.forEach { $0.resume() }
    }

    private func conclude(_ next: AgentPhase) {
        stderrTail = process?.stderrTail ?? stderrTail
        teardown()
        phase = next
    }

    private func handshake(generation: Int, connection: AgentConnection, launch: Launch) async {
        do {
            let hello = try await connection.request("initialize", InitializeParams(clientInfo: Implementation(name: "nativeView", version: "0.1.0")), as: InitializeResult.self)
            guard generation == self.generation else { return }
            guard hello.protocolVersion == 1 else {
                conclude(.failed("The agent speaks ACP version \(hello.protocolVersion), nativeView speaks version 1."))
                return
            }
            agentInfo = hello.agentInfo
            supportsEmbeddedContext = hello.agentCapabilities.embeddedContext
            authMethods = hello.authMethods
            let session = try await connection.request("session/new", NewSessionParams(cwd: launch.workspace.path, mcpServers: launch.mcpServers), as: NewSessionResult.self)
            guard generation == self.generation else { return }
            sessionID = session.sessionId
            phase = .ready
        } catch {
            guard generation == self.generation else { return }
            switch Self.classify(error) {
            case .login: conclude(.needsLogin(AgentMessages.login(methods: authMethods)))
            case .closed: break
            case .message(let text): conclude(.failed(text))
            }
        }
    }

    private func runPrompt(generation: Int, connection: AgentConnection, sessionID: String, blocks: [ContentBlock]) async {
        do {
            let result = try await connection.request("session/prompt", PromptParams(sessionId: sessionID, prompt: blocks), as: PromptResult.self)
            await drainEvents(connection)
            guard generation == self.generation else { return }
            if let note = AgentMessages.stop(result.stopReason) {
                transcript.appendNotice(note, severity: result.stopReason == .cancelled ? .info : .warning)
            }
            finishTurn()
        } catch {
            await drainEvents(connection)
            guard generation == self.generation else { return }
            switch Self.classify(error) {
            case .login:
                conclude(.needsLogin(AgentMessages.login(methods: authMethods)))
            case .closed:
                break
            case .message(let text):
                transcript.appendNotice("The prompt failed: \(text)", severity: .error)
                finishTurn()
            }
        }
    }

    private func finishTurn() {
        permissions = []
        cancelling = false
        phase = .ready
    }

    private func drainEvents(_ connection: AgentConnection) async {
        let id = UUID()
        await withCheckedContinuation { continuation in
            barriers[id] = continuation
            connection.barrier(id)
        }
    }

    private func consume(generation: Int, connection: AgentConnection, process: AgentProcess) async {
        for await event in connection.events {
            guard generation == self.generation else { return }
            switch event {
            case .notification(let method, let params): handle(notification: method, params: params)
            case .request(let id, let method, let params): await handle(request: id, method: method, params: params, connection: connection)
            case .dropped: droppedMessages += 1
            case .barrier(let id): barriers.removeValue(forKey: id)?.resume()
            }
        }
        guard generation == self.generation else { return }
        process.terminate()
    }

    private func handle(notification method: String, params: JSONValue?) {
        guard method == "session/update" else { return }
        guard let params, let notification = try? params.decoded(SessionNotification.self) else {
            droppedMessages += 1
            return
        }
        transcript.apply(notification.update)
    }

    private func handle(request id: RequestID, method: String, params: JSONValue?, connection: AgentConnection) async {
        guard method == "session/request_permission" else {
            try? await connection.respond(id: id, error: RPCError(code: RPCError.methodNotFound, message: "Method not found: \(method)"))
            return
        }
        guard let params, let request = try? params.decoded(PermissionRequest.self) else {
            droppedMessages += 1
            try? await connection.respond(id: id, error: RPCError(code: RPCError.invalidParams, message: "Invalid permission request"))
            return
        }
        if cancelling {
            try? await connection.respond(id: id, result: Self.cancelledOutcome)
            return
        }
        permissions.append(PermissionPrompt(id: id, title: title(for: request.toolCall), kind: request.toolCall.kind, input: request.toolCall.rawInput, options: request.options))
    }

    private func title(for call: ToolCallUpdate) -> String {
        if let title = call.title { return title }
        for item in transcript.items.reversed() {
            if case .tool(let existing) = item.kind, existing.toolCallId == call.toolCallId { return existing.title }
        }
        return "Tool call"
    }

    private func watchExit(generation: Int, process: AgentProcess) async {
        for await status in process.exits {
            guard generation == self.generation else { return }
            conclude(.failed(AgentMessages.exit(status: status)))
        }
    }

    private enum Failure {
        case login
        case closed
        case message(String)
    }

    private static func classify(_ error: any Error) -> Failure {
        switch error {
        case ConnectionError.closed: .closed
        case ConnectionError.rpc(let rpc) where rpc.code == RPCError.authRequired: .login
        case ConnectionError.rpc(let rpc): .message(rpc.message)
        case ConnectionError.encoding(let text): .message(text)
        default: .message("\(error)")
        }
    }
}
