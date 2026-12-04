import Foundation

public struct SessionTab: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var sessionID: String?
    public var title: String?

    public init(id: UUID = UUID(), sessionID: String? = nil, title: String? = nil) {
        self.id = id
        self.sessionID = sessionID
        self.title = title
    }
}

public struct SessionTabs: Codable, Sendable, Equatable {
    public private(set) var tabs: [SessionTab]
    public private(set) var selected: UUID

    public init() {
        let first = SessionTab()
        tabs = [first]
        selected = first.id
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let stored = try container.decode([SessionTab].self, forKey: .tabs)
        let chosen = try container.decodeIfPresent(UUID.self, forKey: .selected)
        self.init(tabs: stored, selected: chosen)
    }

    private init(tabs stored: [SessionTab], selected chosen: UUID?) {
        var seenIDs = Set<UUID>()
        var seenSessions = Set<String>()
        var kept: [SessionTab] = []
        for var tab in stored where seenIDs.insert(tab.id).inserted {
            if let session = tab.sessionID, !seenSessions.insert(session).inserted { tab.sessionID = nil }
            kept.append(tab)
        }
        guard let first = kept.first else {
            self = SessionTabs()
            return
        }
        tabs = kept
        selected = kept.contains { $0.id == chosen } ? chosen ?? first.id : first.id
    }

    public static func restored(from data: Data?, lastSession: String?) -> SessionTabs {
        if let data { return (try? JSONDecoder().decode(SessionTabs.self, from: data)) ?? SessionTabs() }
        guard let lastSession else { return SessionTabs() }
        var seeded = SessionTabs()
        seeded.bind(seeded.selected, to: lastSession)
        return seeded
    }

    public func encoded() -> Data? {
        try? JSONEncoder().encode(self)
    }

    public func tab(_ id: UUID) -> SessionTab? {
        tabs.first { $0.id == id }
    }

    public func tab(holding sessionID: String) -> SessionTab? {
        tabs.first { $0.sessionID == sessionID }
    }

    @discardableResult
    public mutating func add(sessionID: String? = nil, title: String? = nil) -> UUID {
        if let sessionID, let holder = tab(holding: sessionID) {
            selected = holder.id
            return holder.id
        }
        let tab = SessionTab(sessionID: sessionID, title: title)
        tabs.append(tab)
        selected = tab.id
        return tab.id
    }

    public mutating func select(_ id: UUID) {
        guard tab(id) != nil else { return }
        selected = id
    }

    public mutating func close(_ id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs.remove(at: index)
        if tabs.isEmpty {
            self = SessionTabs()
        } else if selected == id {
            selected = tabs[min(index, tabs.count - 1)].id
        }
    }

    public mutating func bind(_ id: UUID, to sessionID: String) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        for other in tabs.indices where other != index && tabs[other].sessionID == sessionID { tabs[other].sessionID = nil }
        tabs[index].sessionID = sessionID
    }

    public mutating func retitle(_ id: UUID, to title: String?) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[index].title = title
    }

    private enum CodingKeys: String, CodingKey {
        case tabs
        case selected
    }
}
