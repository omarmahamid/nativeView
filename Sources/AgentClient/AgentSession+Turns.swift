import Foundation

extension AgentSession {
    static let cancelledOutcome: JSONValue = ["outcome": ["outcome": "cancelled"]]

    @discardableResult
    public func send(_ blocks: [ContentBlock], display: String, attachment: String? = nil) -> Bool {
        let prompt = QueuedPrompt(blocks: blocks, display: display, attachment: attachment)
        switch phase {
        case .ready:
            dispatch(prompt)
            return true
        case .running:
            queue.append(prompt)
            return true
        case .stopped, .starting, .loading, .failed, .needsLogin:
            return false
        }
    }

    @discardableResult
    public func cancel() -> [String] {
        guard phase == .running, let connection, let sessionID else { return [] }
        let dropped = queue.map(\.display)
        queue = []
        cancelling = true
        let queued = permissions
        permissions = []
        Task {
            try? await connection.notify("session/cancel", ["sessionId": .string(sessionID)])
            for prompt in queued {
                try? await connection.respond(id: prompt.id, result: Self.cancelledOutcome)
            }
        }
        return dropped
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

    func dispatch(_ prompt: QueuedPrompt) {
        guard let connection, let sessionID else { return }
        transcript.appendUser(prompt.display, attachment: prompt.attachment)
        phase = .running
        cancelling = false
        let generation = generation
        tasks.append(Task {
            await self.runPrompt(generation: generation, connection: connection, sessionID: sessionID, blocks: prompt.blocks)
        })
    }

    func runPrompt(generation: Int, connection: AgentConnection, sessionID: String, blocks: [ContentBlock]) async {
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

    func finishTurn() {
        permissions = []
        cancelling = false
        phase = .ready
        if let sessionID { onSessionUsed?(sessionID) }
        refreshSessions()
        if !queue.isEmpty { dispatch(queue.removeFirst()) }
    }

    func drainEvents(_ connection: AgentConnection) async {
        let id = UUID()
        await withCheckedContinuation { continuation in
            barriers[id] = continuation
            connection.barrier(id)
        }
    }

    func consume(generation: Int, connection: AgentConnection, process: AgentProcess) async {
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
        if let sessionID, notification.sessionId != sessionID { return }
        transcript.apply(notification.update, replaying: phase == .loading)
        facts.apply(.update(notification.update))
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
        permissions.append(PermissionPrompt(id: id, toolCallId: request.toolCall.toolCallId, title: title(for: request.toolCall), kind: request.toolCall.kind, input: request.toolCall.rawInput, options: request.options))
    }

    private func title(for call: ToolCallUpdate) -> String {
        if let title = call.title { return title }
        for item in transcript.items.reversed() {
            if case .tool(let existing) = item.kind, existing.toolCallId == call.toolCallId { return existing.title }
        }
        return "Tool call"
    }
}
