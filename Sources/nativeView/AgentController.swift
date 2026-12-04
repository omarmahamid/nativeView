import AgentClient
import AppKit
import MarketCore
import MarketTools
import Observation

@MainActor
@Observable
final class AgentController {
    let session = AgentSession()
    var includeChart = true
    var draft = ""

    init() {
        let session = session
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { session.terminateNow() }
        }
    }

    func start() {
        let server = McpBinary.serverConfig(socketPath: ToolSocketPath.resolved())
        let notice = server == nil ? "The market data tools are unavailable: \(McpBinary.name) was not found at \(McpBinary.path). Build the app with Scripts/bundle.sh." : nil
        session.start(command: AgentSettings.command, workspace: AgentWorkspace.standard().root, mcpServers: server.map { [$0] } ?? [], notice: notice)
    }
}
