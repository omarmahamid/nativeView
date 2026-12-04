import Foundation
import MarketTools
import os

final class StdoutWriter: Sendable {
    private let lock = OSAllocatedUnfairLock()

    func send(_ message: ToolJSON) {
        guard let data = try? message.encoded() else { return }
        lock.withLock {
            FileHandle.standardOutput.write(data + Data([UInt8(ascii: "\n")]))
        }
    }
}

func log(_ text: String) {
    FileHandle.standardError.write(Data("nativeview-mcp: \(text)\n".utf8))
}
