import Foundation

public struct SlashEntry: Sendable, Equatable, Identifiable {
    public enum Source: Sendable, Equatable {
        case agent
        case client(ClientCommand)
    }

    public let source: Source
    public let name: String
    public let description: String
    public let hint: String?

    public var id: String {
        switch source {
        case .agent: "agent:\(name)"
        case .client: "client:\(name)"
        }
    }

    public var completion: String { "/\(name) " }
}

public enum ClientCommand: Sendable, Equatable {
    case analyzeChart

    public static let all: [(command: ClientCommand, name: String, description: String)] = [
        (.analyzeChart, "analyze", "Analyze the chart on screen (attaches it)"),
    ]
}

public enum SlashMenu {
    public static func query(in draft: String) -> String? {
        guard draft.hasPrefix("/") else { return nil }
        let body = draft.dropFirst()
        guard !body.contains(where: \.isWhitespace) else { return nil }
        return String(body).lowercased()
    }

    public static func entries(for draft: String, commands: [AgentCommand], clientCommandsAvailable: Bool = true) -> [SlashEntry] {
        guard let query = query(in: draft) else { return [] }
        var all: [SlashEntry] = []
        if clientCommandsAvailable {
            all += ClientCommand.all.map { SlashEntry(source: .client($0.command), name: $0.name, description: $0.description, hint: nil) }
        }
        all += commands.map { SlashEntry(source: .agent, name: $0.name, description: $0.description, hint: $0.hint) }
        guard !query.isEmpty else { return all }
        let ranked = all.compactMap { entry -> (rank: Int, entry: SlashEntry)? in
            let name = entry.name.lowercased()
            if name.hasPrefix(query) { return (0, entry) }
            if name.contains(query) { return (1, entry) }
            if entry.description.lowercased().contains(query) { return (2, entry) }
            return nil
        }
        return ranked.enumerated().sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element.entry)
    }
}
