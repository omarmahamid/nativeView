import AgentClient
import Foundation
import MarketCore

enum AgentPreferences {
    private static let choicesKey = PreferenceKeys.agentChoices
    private static let sessionsKey = PreferenceKeys.agentLastSessions

    static func remembered() -> RememberedChoices {
        guard let data = UserDefaults.standard.data(forKey: choicesKey) else { return RememberedChoices() }
        return (try? JSONDecoder().decode(RememberedChoices.self, from: data)) ?? RememberedChoices()
    }

    static func save(_ choices: RememberedChoices) {
        guard let data = try? JSONEncoder().encode(choices) else { return }
        UserDefaults.standard.set(data, forKey: choicesKey)
    }

    static func lastSession(in workspace: URL) -> String? {
        let stored = UserDefaults.standard.dictionary(forKey: sessionsKey) as? [String: String]
        return stored?[workspace.path]
    }

    static func setLastSession(_ id: String, in workspace: URL) {
        var stored = (UserDefaults.standard.dictionary(forKey: sessionsKey) as? [String: String]) ?? [:]
        stored[workspace.path] = id
        UserDefaults.standard.set(stored, forKey: sessionsKey)
    }
}
