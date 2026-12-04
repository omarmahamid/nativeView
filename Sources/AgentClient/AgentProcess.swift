import Darwin
import Foundation

public enum AgentProcessError: Error, Sendable, Equatable {
    case spawnFailed(String)
}

public final class AgentProcess: @unchecked Sendable {
    public static let stderrLineLimit = 50

    public let lines: AsyncStream<String>
    public let exits: AsyncStream<Int32>
    public let pid: pid_t

    private let state = NSLock()
    private let writing = NSLock()
    private var alive = true
    private var tail: [String] = []
    private var input: Int32

    public init(command: String, workingDirectory: URL, shell: String = "/bin/zsh") throws {
        let (lines, lineSink) = AsyncStream.makeStream(of: String.self)
        let (exits, exitSink) = AsyncStream.makeStream(of: Int32.self)
        self.lines = lines
        self.exits = exits
        let launched = try Self.spawn(shell: shell, command: command, workingDirectory: workingDirectory)
        pid = launched.pid
        input = launched.input
        let readers = DispatchGroup()
        PipeLines.read(descriptor: launched.output, group: readers, onLine: { lineSink.yield($0) }, onEnd: { lineSink.finish() })
        PipeLines.read(descriptor: launched.errors, group: readers, onLine: { [weak self] in self?.remember(stderr: $0) })
        Self.watch(pid: launched.pid, readers: readers) { [weak self] status in
            self?.markExited()
            exitSink.yield(status)
            exitSink.finish()
        }
    }

    deinit {
        killNow()
    }

    public var isAlive: Bool {
        state.withLock { alive }
    }

    public var stderrTail: [String] {
        state.withLock { tail }
    }

    public func write(_ line: String) throws {
        try writing.withLock {
            guard input >= 0 else { throw AgentProcessError.spawnFailed("agent input is closed") }
            let bytes = Array((line + "\n").utf8)
            var offset = 0
            while offset < bytes.count {
                let written = bytes[offset...].withUnsafeBytes { Darwin.write(input, $0.baseAddress, $0.count) }
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { throw AgentProcessError.spawnFailed("write failed: \(String(cString: strerror(errno)))") }
                offset += written
            }
        }
    }

    public func terminate(grace: TimeInterval = 1.5) {
        signalGroup(SIGTERM)
        DispatchQueue.global().asyncAfter(deadline: .now() + grace) { [weak self] in
            self?.killNow()
        }
    }

    public func killNow() {
        signalGroup(SIGKILL)
    }

    private func signalGroup(_ signal: Int32) {
        let running = state.withLock { alive }
        if running { kill(-pid, signal) }
    }

    private func remember(stderr line: String) {
        state.withLock {
            tail.append(line)
            if tail.count > Self.stderrLineLimit { tail.removeFirst(tail.count - Self.stderrLineLimit) }
        }
    }

    private func markExited() {
        state.withLock { alive = false }
        writing.withLock {
            if input >= 0 { close(input) }
            input = -1
        }
    }

    private static func watch(pid: pid_t, readers: DispatchGroup, onExit: @escaping @Sendable (Int32) -> Void) {
        Thread.detachNewThread {
            var raw: Int32 = 0
            while waitpid(pid, &raw, 0) < 0 && errno == EINTR {}
            kill(-pid, SIGKILL)
            _ = readers.wait(timeout: .now() + 1)
            let signal = raw & 0x7f
            onExit(signal == 0 ? (raw >> 8) & 0xff : 128 + signal)
        }
    }

    private static func spawn(shell: String, command: String, workingDirectory: URL) throws -> (pid: pid_t, input: Int32, output: Int32, errors: Int32) {
        var inputPipe: [Int32] = [0, 0]
        var outputPipe: [Int32] = [0, 0]
        var errorPipe: [Int32] = [0, 0]
        guard pipe(&inputPipe) == 0, pipe(&outputPipe) == 0, pipe(&errorPipe) == 0 else {
            throw AgentProcessError.spawnFailed("pipe failed: \(String(cString: strerror(errno)))")
        }
        for descriptor in inputPipe + outputPipe + errorPipe {
            _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        }
        _ = fcntl(inputPipe[1], F_SETNOSIGPIPE, 1)

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, inputPipe[0], 0)
        posix_spawn_file_actions_adddup2(&actions, outputPipe[1], 1)
        posix_spawn_file_actions_adddup2(&actions, errorPipe[1], 2)
        posix_spawn_file_actions_addchdir_np(&actions, workingDirectory.path)

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP))
        posix_spawnattr_setpgroup(&attributes, 0)

        let argumentStrings: [String] = [shell, "-lic", "exec " + command]
        let environmentStrings: [String] = ProcessInfo.processInfo.environment.map { "\($0.key)=\($0.value)" }
        let arguments: [UnsafeMutablePointer<CChar>?] = argumentStrings.map { strdup($0) } + [nil]
        let environment: [UnsafeMutablePointer<CChar>?] = environmentStrings.map { strdup($0) } + [nil]
        defer {
            arguments.forEach { free($0) }
            environment.forEach { free($0) }
        }

        var pid: pid_t = 0
        let status = posix_spawn(&pid, shell, &actions, &attributes, arguments, environment)
        close(inputPipe[0])
        close(outputPipe[1])
        close(errorPipe[1])
        guard status == 0 else {
            close(inputPipe[1])
            close(outputPipe[0])
            close(errorPipe[0])
            throw AgentProcessError.spawnFailed("posix_spawn failed: \(String(cString: strerror(status)))")
        }
        return (pid, inputPipe[1], outputPipe[0], errorPipe[0])
    }
}
