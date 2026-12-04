import Darwin
import Foundation

enum ToolSocketError: Error, Equatable, CustomStringConvertible {
    case pathTooLong(String)
    case notASocket(String)
    case alreadyServed(String)
    case system(String, Int32)

    var description: String {
        switch self {
        case .pathTooLong(let path): "Socket path is too long: \(path)"
        case .notASocket(let path): "Refusing to replace a file that is not a socket: \(path)"
        case .alreadyServed(let path): "Another nativeView is already serving \(path)"
        case .system(let call, let code): "\(call) failed: \(String(cString: strerror(code)))"
        }
    }
}

enum UnixSocket {
    static let maxLineBytes = 4 << 20

    static func listen(at path: String) throws -> Int32 {
        try clearStale(path)
        let descriptor = try makeSocket()
        var address = try address(for: path)
        let bound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0 else {
            let code = errno
            close(descriptor)
            throw ToolSocketError.system("bind", code)
        }
        chmod(path, 0o600)
        guard Darwin.listen(descriptor, 64) == 0 else {
            let code = errno
            close(descriptor)
            unlink(path)
            throw ToolSocketError.system("listen", code)
        }
        return descriptor
    }

    static func connect(to path: String) -> Result<Int32, ToolSocketError> {
        do {
            let descriptor = try makeSocket()
            var address = try address(for: path)
            let flags = fcntl(descriptor, F_GETFL)
            _ = fcntl(descriptor, F_SETFL, flags | O_NONBLOCK)
            let result = withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
            }
            guard result == 0 else {
                let code = errno
                close(descriptor)
                return .failure(.system("connect", code))
            }
            _ = fcntl(descriptor, F_SETFL, flags)
            return .success(descriptor)
        } catch let error as ToolSocketError {
            return .failure(error)
        } catch {
            return .failure(.system("connect", EIO))
        }
    }

    static func write(_ data: Data, to descriptor: Int32) -> Bool {
        var offset = 0
        return data.withUnsafeBytes { buffer in
            while offset < buffer.count {
                let sent = Darwin.write(descriptor, buffer.baseAddress?.advanced(by: offset), buffer.count - offset)
                if sent < 0 && errno == EINTR { continue }
                guard sent > 0 else { return false }
                offset += sent
            }
            return true
        }
    }

    static func setSendTimeout(_ seconds: Int, on descriptor: Int32) {
        var value = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &value, socklen_t(MemoryLayout<timeval>.size))
    }

    private static func makeSocket() throws -> Int32 {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw ToolSocketError.system("socket", errno) }
        var enabled: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
        return descriptor
    }

    private static func address(for path: String) throws -> sockaddr_un {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let bytes = Array(path.utf8CString)
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { throw ToolSocketError.pathTooLong(path) }
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            for (index, byte) in bytes.enumerated() { buffer[index] = UInt8(bitPattern: byte) }
        }
        return address
    }

    private static func clearStale(_ path: String) throws {
        var info = stat()
        guard lstat(path, &info) == 0 else { return }
        guard info.st_mode & S_IFMT == S_IFSOCK else { throw ToolSocketError.notASocket(path) }
        if case .success(let live) = connect(to: path) {
            close(live)
            throw ToolSocketError.alreadyServed(path)
        }
        unlink(path)
    }
}

struct LineReader {
    private let descriptor: Int32
    private var buffer = Data()

    init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    mutating func nextLine(keepWaiting: () -> Bool) -> Data? {
        var chunk = [UInt8](repeating: 0, count: 65536)
        while true {
            if let newline = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let line = buffer[buffer.startIndex..<newline]
                buffer.removeSubrange(buffer.startIndex...newline)
                return Data(line)
            }
            guard keepWaiting(), buffer.count <= UnixSocket.maxLineBytes else { return nil }
            var watch = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            let ready = poll(&watch, 1, 200)
            if ready < 0 && errno == EINTR { continue }
            guard ready >= 0 else { return nil }
            guard ready > 0 else { continue }
            let received = read(descriptor, &chunk, chunk.count)
            if received < 0 && errno == EINTR { continue }
            guard received > 0 else { return buffer.isEmpty ? nil : takeRemainder() }
            buffer.append(contentsOf: chunk[0..<received])
        }
    }

    private mutating func takeRemainder() -> Data {
        defer { buffer = Data() }
        return buffer
    }
}
