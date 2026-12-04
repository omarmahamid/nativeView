import Foundation

extension AgentSession {
    enum Failure {
        case login
        case closed
        case message(String)
    }

    static func classify(_ error: any Error) -> Failure {
        switch error {
        case ConnectionError.closed: .closed
        case ConnectionError.rpc(let rpc) where rpc.code == RPCError.authRequired: .login
        case ConnectionError.rpc(let rpc): .message(rpc.message)
        case ConnectionError.encoding(let text): .message(text)
        default: .message("\(error)")
        }
    }

    func begin(resume: String?) {
        guard let launch else { return }
        teardown()
        resetConversation()
        agentInfo = nil
        stderrTail = []
        droppedMessages = 0
        capabilities = .none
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
                Task { await self.handshake(generation: generation, connection: connection, launch: launch, resume: resume) },
                Task { await self.consume(generation: generation, connection: connection, process: process) },
                Task { await self.watchExit(generation: generation, process: process) },
            ]
        } catch {
            phase = .failed("Could not start the agent: \(error)")
        }
    }

    func resetConversation(notice: String? = nil) {
        transcript = Transcript()
        if let text = launch?.notice { transcript.appendNotice(text, severity: .warning) }
        if let notice { transcript.appendNotice(notice, severity: .warning) }
        facts.apply(.reset)
        queue = []
        sessionID = nil
    }

    func teardown() {
        generation += 1
        tasks.forEach { $0.cancel() }
        tasks = []
        process?.terminate()
        process = nil
        connection = nil
        processID = nil
        permissions = []
        queue = []
        cancelling = false
        let waiting = barriers
        barriers = [:]
        waiting.values.forEach { $0.resume() }
    }

    func conclude(_ next: AgentPhase) {
        stderrTail = process?.stderrTail ?? stderrTail
        teardown()
        phase = next
    }

    func handshake(generation: Int, connection: AgentConnection, launch: Launch, resume: String?) async {
        do {
            let hello = try await connection.request("initialize", InitializeParams(clientInfo: Implementation(name: "nativeView", version: "0.1.0")), as: InitializeResult.self)
            guard generation == self.generation else { return }
            guard hello.protocolVersion == 1 else {
                conclude(.failed("The agent speaks ACP version \(hello.protocolVersion), nativeView speaks version 1."))
                return
            }
            agentInfo = hello.agentInfo
            capabilities = hello.agentCapabilities
            authMethods = hello.authMethods
            if let resume, try await reopen(resume, generation: generation, connection: connection, launch: launch) { return }
            guard generation == self.generation else { return }
            let session = try await connection.request("session/new", NewSessionParams(cwd: launch.workspace.path, mcpServers: launch.mcpServers), as: NewSessionResult.self)
            guard generation == self.generation else { return }
            sessionID = session.sessionId
            facts.apply(.setup(session.setup))
            await restoreChoices(generation: generation, connection: connection, sessionID: session.sessionId)
            guard generation == self.generation else { return }
            phase = .ready
            refreshSessions()
        } catch {
            guard generation == self.generation else { return }
            switch Self.classify(error) {
            case .login: conclude(.needsLogin(AgentMessages.login(methods: authMethods)))
            case .closed: break
            case .message(let text): conclude(.failed(text))
            }
        }
    }

    private func reopen(_ target: String, generation: Int, connection: AgentConnection, launch: Launch) async throws -> Bool {
        let replays = capabilities.loadSession
        guard replays || capabilities.resumeSession else {
            resetConversation(notice: "This agent cannot reopen sessions, so a new one was started.")
            return false
        }
        sessionID = target
        phase = .loading
        do {
            let params = ReopenParams(sessionId: target, cwd: launch.workspace.path, mcpServers: launch.mcpServers)
            let setup = try await connection.request(replays ? "session/load" : "session/resume", params, as: SessionSetup.self)
            await drainEvents(connection)
            guard generation == self.generation else { return true }
            facts.apply(.setup(setup))
            if !replays { transcript.appendNotice("Resumed without the earlier messages, this agent does not replay history.", severity: .info) }
            phase = .ready
            onSessionUsed?(target)
            refreshSessions()
            return true
        } catch {
            guard generation == self.generation else { return true }
            guard case .message(let text) = Self.classify(error) else { throw error }
            resetConversation(notice: "Could not reopen that session (\(text)). A new one was started.")
            return false
        }
    }

    private func restoreChoices(generation: Int, connection: AgentConnection, sessionID: String) async {
        for category in RememberedChoices.categories {
            guard generation == self.generation, let step = remembered.restoreStep(for: category, in: facts) else { continue }
            _ = await applyChoice(step.target, value: step.value, label: category.rawValue.replacingOccurrences(of: "_", with: " "), connection: connection, sessionID: sessionID)
        }
    }

    func watchExit(generation: Int, process: AgentProcess) async {
        for await status in process.exits {
            guard generation == self.generation else { return }
            conclude(.failed(AgentMessages.exit(status: status)))
        }
    }
}
