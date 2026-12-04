import AgentClient
import Foundation
import MarketTools

enum McpBinary {
    static let name = "tickwise-mcp"

    static var url: URL {
        let executable = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
        return executable.deletingLastPathComponent().appendingPathComponent(name)
    }

    static var path: String { url.path }

    static var isInstalled: Bool { FileManager.default.isExecutableFile(atPath: path) }

    static var registrationCommand: String { "claude mcp add tickwise -- \"\(path)\"" }

    static func serverConfig(socketPath: String) -> McpServerConfig? {
        guard isInstalled else { return nil }
        return McpServerConfig(name: "tickwise", command: path, env: [EnvVariable(name: ToolSocketPath.environmentKey, value: socketPath)])
    }
}
