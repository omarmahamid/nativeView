import Foundation

public enum ConnectionError: Error, Sendable, Equatable {
    case closed
    case rpc(RPCError)
    case encoding(String)
}

public enum InboundEvent: Sendable {
    case notification(method: String, params: JSONValue?)
    case request(id: RequestID, method: String, params: JSONValue?)
    case dropped(String)
    case barrier(UUID)
}

public actor AgentConnection {
    public nonisolated let events: AsyncStream<InboundEvent>

    private let process: AgentProcess
    private let sink: AsyncStream<InboundEvent>.Continuation
    private var pending: [Int: CheckedContinuation<JSONValue, any Error>] = [:]
    private var nextID = 1
    private var closed = false

    public init(process: AgentProcess) {
        self.process = process
        (events, sink) = AsyncStream.makeStream(of: InboundEvent.self)
        Task { await self.pump() }
    }

    public func request<Result: Decodable>(_ method: String, _ params: some Encodable, as type: Result.Type = Result.self) async throws -> Result {
        let value = try JSONValue(encoding: params)
        let result = try await send(method: method, params: value)
        do {
            return try result.decoded(Result.self)
        } catch {
            throw ConnectionError.encoding("\(method) returned an unreadable result: \(error)")
        }
    }

    public func notify(_ method: String, _ params: JSONValue) throws {
        try write(["jsonrpc": "2.0", "method": .string(method), "params": params])
    }

    public func respond(id: RequestID, result: JSONValue) throws {
        try write(["jsonrpc": "2.0", "id": try JSONValue(encoding: id), "result": result])
    }

    public func respond(id: RequestID, error: RPCError) throws {
        try write(["jsonrpc": "2.0", "id": try JSONValue(encoding: id), "error": try JSONValue(encoding: error)])
    }

    public nonisolated func barrier(_ id: UUID) {
        sink.yield(.barrier(id))
    }

    private func send(method: String, params: JSONValue) async throws -> JSONValue {
        guard !closed else { throw ConnectionError.closed }
        let id = nextID
        nextID += 1
        return try await withCheckedThrowingContinuation { continuation in
            pending[id] = continuation
            do {
                try write(["jsonrpc": "2.0", "id": .number(Double(id)), "method": .string(method), "params": params])
            } catch {
                pending[id] = nil
                continuation.resume(throwing: error)
            }
        }
    }

    private func write(_ message: JSONValue) throws {
        guard !closed else { throw ConnectionError.closed }
        do {
            try process.write(message.compactText)
        } catch {
            throw ConnectionError.closed
        }
    }

    private func pump() async {
        for await line in process.lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("{") else { continue }
            guard let message = InboundMessage.parse(trimmed) else {
                sink.yield(.dropped("unreadable message: \(trimmed.prefix(200))"))
                continue
            }
            route(message)
        }
        closed = true
        let outstanding = pending
        pending = [:]
        for continuation in outstanding.values {
            continuation.resume(throwing: ConnectionError.closed)
        }
        sink.finish()
    }

    private func route(_ message: InboundMessage) {
        switch message {
        case .request(let id, let method, let params):
            sink.yield(.request(id: id, method: method, params: params))
        case .notification(let method, let params):
            sink.yield(.notification(method: method, params: params))
        case .response(let id, let result):
            resolve(id)?.resume(returning: result)
        case .failure(let id, let error):
            resolve(id)?.resume(throwing: ConnectionError.rpc(error))
        }
    }

    private func resolve(_ id: RequestID) -> CheckedContinuation<JSONValue, any Error>? {
        guard case .int(let number) = id else { return nil }
        return pending.removeValue(forKey: number)
    }
}
