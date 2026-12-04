import Darwin
import Foundation

public struct ToolSocketClient: Sendable {
    public static let notRunningText = "nativeView is not running. Open the app and try again."

    private let path: String
    private let timeout: TimeInterval

    public init(path: String, timeout: TimeInterval = 30) {
        self.path = path
        self.timeout = timeout
    }

    public func call(_ request: ToolRequest) async -> ToolResponse {
        let path = path
        let timeout = timeout
        return await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                continuation.resume(returning: Self.exchange(request, path: path, timeout: timeout))
            }
        }
    }

    private static func exchange(_ request: ToolRequest, path: String, timeout: TimeInterval) -> ToolResponse {
        let descriptor: Int32
        switch UnixSocket.connect(to: path) {
        case .success(let connected): descriptor = connected
        case .failure(let failure): return .error(Self.text(for: failure))
        }
        defer { close(descriptor) }
        guard let line = try? request.line(), UnixSocket.write(line, to: descriptor) else {
            return .error("Could not send the request to nativeView.")
        }
        let deadline = Date().addingTimeInterval(timeout)
        var reader = LineReader(descriptor: descriptor)
        guard let reply = reader.nextLine(keepWaiting: { Date() < deadline }) else {
            return .error(Date() >= deadline ? "nativeView did not answer within \(Int(timeout)) seconds." : "nativeView closed the connection without answering.")
        }
        return (try? ToolResponse(line: reply)) ?? .error("nativeView sent an unreadable answer.")
    }

    private static func text(for failure: ToolSocketError) -> String {
        guard case .system(_, let code) = failure else { return "\(failure)" }
        switch code {
        case ENOENT, ECONNREFUSED, ENOTDIR, ENOTSOCK: return notRunningText
        default: return "\(failure)"
        }
    }
}
