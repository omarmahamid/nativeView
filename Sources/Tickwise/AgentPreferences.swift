import AgentClient
import Foundation
import MarketCore

enum AgentPreferences {
    private static let choicesKey = PreferenceKeys.agentChoices
    private static let sessionsKey = PreferenceKeys.agentLastSessions
    private static let tabsKey = PreferenceKeys.agentTabs

    static func remembered() -> RememberedChoices {
        guard let data = UserDefaults.standard.data(forKey: choicesKey) else { return RememberedChoices() }
        return (try? JSONDecoder().decode(RememberedChoices.self, from: data)) ?? RememberedChoices()
    }

    static func save(_ choices: RememberedChoices) {
        guard let data = try? JSONEncoder().encode(choices) else { return }
        UserDefaults.standard.set(data, forKey: choicesKey)
    }

    static func tabs(in workspace: URL) -> SessionTabs {
        let stored = UserDefaults.standard.dictionary(forKey: tabsKey) as? [String: Data]
        return SessionTabs.restored(from: stored?[workspace.path], lastSession: lastSession(in: workspace))
    }

    static func save(_ tabs: SessionTabs, in workspace: URL) {
        guard let data = tabs.encoded() else { return }
        var stored = (UserDefaults.standard.dictionary(forKey: tabsKey) as? [String: Data]) ?? [:]
        stored[workspace.path] = data
        UserDefaults.standard.set(stored, forKey: tabsKey)
    }

    private static func lastSession(in workspace: URL) -> String? {
        let stored = UserDefaults.standard.dictionary(forKey: sessionsKey) as? [String: String]
        return stored?[workspace.path]
    }
}
