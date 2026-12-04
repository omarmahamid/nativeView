import Foundation

final class WebSocketConnection: Sendable {
    private let task: URLSessionWebSocketTask

    init(request: URLRequest, session: URLSession) {
        task = session.webSocketTask(with: request)
        task.resume()
    }

    func send(_ text: String) async throws {
        do {
            try await task.send(.string(text))
        } catch {
            throw FeedError.transport(error.localizedDescription)
        }
    }

    func receive() async throws -> Data {
        try await withTaskCancellationHandler {
            do {
                switch try await task.receive() {
                case .string(let text): return Data(text.utf8)
                case .data(let data): return data
                @unknown default: return Data()
                }
            } catch {
                if Task.isCancelled { throw CancellationError() }
                throw FeedError.transport(error.localizedDescription)
            }
        } onCancel: {
            task.cancel(with: .goingAway, reason: nil)
        }
    }

    func keepAlive(every interval: Duration = .seconds(20)) -> Task<Void, Never> {
        Task { [task] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                task.sendPing { _ in }
            }
        }
    }

    func close() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
