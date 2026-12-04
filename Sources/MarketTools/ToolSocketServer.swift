import Darwin
import Foundation
import os

public final class ToolSocketServer: Sendable {
    private struct State {
        var running = false
        var exited: DispatchSemaphore?
    }

    private let path: String
    private let dispatcher: ToolDispatcher
    private let state = OSAllocatedUnfairLock(initialState: State())

    private static let sendTimeoutSeconds = 5
    private static let stopWaitSeconds = 2.0

    public init(path: String, host: any MarketToolHost) {
        self.path = path
        dispatcher = ToolDispatcher(host: host)
    }

    public func start() throws {
        guard !isRunning else { return }
        try FileManager.default.createDirectory(at: URL(fileURLWithPath: path).deletingLastPathComponent(), withIntermediateDirectories: true)
        let listener = try UnixSocket.listen(at: path)
        let exited = DispatchSemaphore(value: 0)
        state.withLock {
            $0.running = true
            $0.exited = exited
        }
        Thread.detachNewThread { [self] in
            acceptLoop(on: listener)
            exited.signal()
        }
    }

    public func stop() {
        let exited = state.withLock { state -> DispatchSemaphore? in
            state.running = false
            defer { state.exited = nil }
            return state.exited
        }
        guard let exited else { return }
        unlink(path)
        _ = exited.wait(timeout: .now() + Self.stopWaitSeconds)
    }

    private var isRunning: Bool {
        state.withLock { $0.running }
    }

    private func acceptLoop(on listener: Int32) {
        defer { close(listener) }
        while isRunning {
            var watch = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            let ready = poll(&watch, 1, 200)
            guard ready > 0 else {
                if ready < 0 && errno != EINTR { usleep(50_000) }
                continue
            }
            guard isRunning else { return }
            let connection = accept(listener, nil, nil)
            if connection >= 0 { serve(connection) }
        }
    }

    private func serve(_ connection: Int32) {
        UnixSocket.setSendTimeout(Self.sendTimeoutSeconds, on: connection)
        _ = fcntl(connection, F_SETFD, FD_CLOEXEC)
        let (lines, sink) = AsyncStream.makeStream(of: Data.self)
        Thread.detachNewThread { [self] in
            var reader = LineReader(descriptor: connection)
            while let line = reader.nextLine(keepWaiting: { isRunning }) {
                sink.yield(line)
            }
            sink.finish()
        }
        let dispatcher = dispatcher
        Task {
            for await line in lines {
                let reply = await dispatcher.respond(toLine: line)
                guard UnixSocket.write(reply, to: connection) else { break }
            }
            close(connection)
        }
    }
}
