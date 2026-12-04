import Foundation

enum AgentSettings {
    static let commandKey = "agentCommand"
    static let defaultCommand = "npx -y @agentclientprotocol/claude-agent-acp"
    static let analysisPrompt = "Analyze this chart. Describe the trend and momentum, the key support and resistance levels, what the EMA 20, EMA 50, VWAP and RSI are saying, and anything unusual in the recent bars. Be concrete and cite prices. Do not give investment advice."

    static var command: String {
        let stored = UserDefaults.standard.string(forKey: commandKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return stored.flatMap { $0.isEmpty ? nil : $0 } ?? defaultCommand
    }
}
