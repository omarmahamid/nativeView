import Foundation

func makeQuoteStream(
    _ body: @escaping @Sendable (AsyncThrowingStream<Quote, Error>.Continuation) async throws -> Void
) -> AsyncThrowingStream<Quote, Error> {
    AsyncThrowingStream { continuation in
        let task = Task {
            do {
                try await body(continuation)
                continuation.finish()
            } catch is CancellationError {
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
    }
}
