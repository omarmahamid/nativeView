import Foundation

struct ReopenParams: Encodable {
    let sessionId: String
    let cwd: String
    let mcpServers: [McpServerConfig]
}

struct Ack: Decodable {
    init(from decoder: any Decoder) throws {}
}

extension AgentSession {
    public func choose(_ menu: ChoiceMenu, value: String) {
        guard phase == .ready || phase == .running, let connection, let sessionID else { return }
        guard menu.choices.contains(where: { $0.value == value }), menu.selected != value else { return }
        Task {
            let accepted = await applyChoice(menu.target, value: value, label: menu.title.lowercased(), connection: connection, sessionID: sessionID)
            guard accepted, let category = menu.category else { return }
            remembered.remember(category, value)
            onRemember?(remembered)
        }
    }

    public func toggle(_ control: ToggleControl) {
        guard phase == .ready || phase == .running, let connection, let sessionID else { return }
        Task {
            _ = await applyChoice(.option(control.optionId), value: control.isOn ? "false" : "true", label: control.title.lowercased(), connection: connection, sessionID: sessionID)
        }
    }

    public func refreshSessions() {
        guard capabilities.listSessions, let connection, let launch else { return }
        let generation = generation
        Task {
            let params: JSONValue = ["cwd": .string(launch.workspace.path)]
            guard let list = try? await connection.request("session/list", params, as: SessionList.self), generation == self.generation else { return }
            facts.apply(.history(list.sessions))
        }
    }

    func applyChoice(_ target: ChoiceTarget, value: String, label: String, connection: AgentConnection, sessionID: String) async -> Bool {
        let generation = generation
        facts.apply(.choosing(target, value: value))
        do {
            switch target {
            case .option(let id):
                let params = Self.setOptionParams(sessionID: sessionID, configId: id, value: value, asToggle: facts.isToggle(id))
                let change = try await connection.request("session/set_config_option", params, as: ConfigChange.self)
                guard generation == self.generation else { return false }
                facts.apply(.settled(target, options: change.configOptions))
            case .legacyMode:
                let params: JSONValue = ["sessionId": .string(sessionID), "modeId": .string(value)]
                let _: Ack = try await connection.request("session/set_mode", params)
                guard generation == self.generation else { return false }
                facts.apply(.settled(target, options: nil))
            }
            return true
        } catch {
            guard generation == self.generation else { return false }
            facts.apply(.failed(target))
            if case .message(let text) = Self.classify(error) {
                transcript.appendNotice("Could not change \(label): \(text)", severity: .warning)
            }
            return false
        }
    }

    static func setOptionParams(sessionID: String, configId: String, value: String, asToggle: Bool) -> JSONValue {
        if asToggle {
            return ["sessionId": .string(sessionID), "configId": .string(configId), "type": "boolean", "value": .bool(value == "true")]
        }
        return ["sessionId": .string(sessionID), "configId": .string(configId), "value": .string(value)]
    }
}
