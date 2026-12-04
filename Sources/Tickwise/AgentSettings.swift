import Foundation
import MarketCore

enum AgentSettings {
    static let commandKey = PreferenceKeys.agentCommand
    static let defaultCommand = "npx -y @agentclientprotocol/claude-agent-acp"

    static var command: String {
        let stored = UserDefaults.standard.string(forKey: commandKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return stored.flatMap { $0.isEmpty ? nil : $0 } ?? defaultCommand
    }
}
