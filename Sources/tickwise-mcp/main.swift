import Darwin
import Foundation
import MarketTools

signal(SIGPIPE, SIG_IGN)

let socketPath = ToolSocketPath.resolved()
let server = McpServer(client: ToolSocketClient(path: socketPath))
let writer = StdoutWriter()
log("serving tools from \(socketPath)")

await withTaskGroup(of: Void.self) { group in
    while let line = readLine(strippingNewline: true) {
        guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
        group.addTask {
            if let reply = await server.reply(toLine: Data(line.utf8)) { writer.send(reply) }
        }
    }
}
