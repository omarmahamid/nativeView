import Foundation
import MarketCore

private final class MemoryPreferences: PreferenceStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Any]

    init(_ values: [String: Any] = [:]) {
        self.values = values
    }

    func hasValue(forKey key: String) -> Bool { lock.withLock { values[key] != nil } }
    func flag(forKey key: String) -> Bool { lock.withLock { values[key] as? Bool ?? false } }
    func store(_ value: Any, forKey key: String) { lock.withLock { values[key] = value } }
    func value(forKey key: String) -> Any? { lock.withLock { values[key] } }
}

private final class MemoryCredentials: CredentialStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var held: AlpacaCredentials?
    private(set) var calls: [String] = []
    private let name: String

    init(_ name: String, holding: AlpacaCredentials? = nil) {
        self.name = name
        held = holding
    }

    var holding: AlpacaCredentials? { lock.withLock { held } }
    func exists() -> Bool { record("exists") { held != nil } }
    func load() -> AlpacaCredentials? { record("load") { held } }
    func save(_ credentials: AlpacaCredentials) throws { record("save") { held = credentials } }
    func delete() throws { record("delete") { held = nil } }

    private func record<Value>(_ call: String, _ body: () -> Value) -> Value {
        lock.withLock {
            calls.append("\(name).\(call)")
            return body()
        }
    }
}

enum MigrationChecks {
    private static let newKey = AlpacaCredentials(keyID: "new-id", secret: "new-secret")
    private static let oldKey = AlpacaCredentials(keyID: "old-id", secret: "old-secret")

    static let all: [Check] = [
        Check(name: "Support folder decision covers all four exists/absent combinations") {
            try expectEqual(SupportFolderMigration.decide(legacyExists: true, currentExists: false), .moveLegacyToCurrent)
            try expectEqual(SupportFolderMigration.decide(legacyExists: true, currentExists: true), .leaveAlone)
            try expectEqual(SupportFolderMigration.decide(legacyExists: false, currentExists: true), .leaveAlone)
            try expectEqual(SupportFolderMigration.decide(legacyExists: false, currentExists: false), .leaveAlone)
        },
        Check(name: "Support folder move carries every file across, and never touches either folder when the new one exists or the old one is missing") {
            let root = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: root) }
            let files = ["watchlist.json": "[1]", "alerts.json": "[]", "agent-workspace/CLAUDE.md": "notes", "bars.sqlite": String(repeating: "x", count: 5000)]
            func populate(_ folder: URL) throws {
                for (name, text) in files {
                    let url = folder.appendingPathComponent(name)
                    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try Data(text.utf8).write(to: url)
                }
            }

            let legacyOnly = (old: root.appendingPathComponent("a/old"), new: root.appendingPathComponent("a/new"))
            try FileManager.default.createDirectory(at: legacyOnly.old.deletingLastPathComponent(), withIntermediateDirectories: true)
            try populate(legacyOnly.old)
            try expectEqual(SupportFolderMigration.run(legacy: legacyOnly.old, current: legacyOnly.new), .moved)
            try expect(!FileManager.default.fileExists(atPath: legacyOnly.old.path), "the old folder is moved, not copied")
            for (name, text) in files {
                try expectEqual(try String(contentsOf: legacyOnly.new.appendingPathComponent(name), encoding: .utf8), text)
            }
            try expectEqual(SupportFolderMigration.run(legacy: legacyOnly.old, current: legacyOnly.new), .leftAlone)

            let both = (old: root.appendingPathComponent("b/old"), new: root.appendingPathComponent("b/new"))
            try populate(both.old)
            try FileManager.default.createDirectory(at: both.new, withIntermediateDirectories: true)
            try Data("mine".utf8).write(to: both.new.appendingPathComponent("watchlist.json"))
            try expectEqual(SupportFolderMigration.run(legacy: both.old, current: both.new), .leftAlone)
            try expectEqual(try String(contentsOf: both.new.appendingPathComponent("watchlist.json"), encoding: .utf8), "mine")
            try expect(!FileManager.default.fileExists(atPath: both.new.appendingPathComponent("alerts.json").path), "nothing is merged into the new folder")
            for (name, text) in files {
                try expectEqual(try String(contentsOf: both.old.appendingPathComponent(name), encoding: .utf8), text)
            }

            let newOnly = (old: root.appendingPathComponent("c/old"), new: root.appendingPathComponent("c/new"))
            try populate(newOnly.new)
            try expectEqual(SupportFolderMigration.run(legacy: newOnly.old, current: newOnly.new), .leftAlone)
            try expect(!FileManager.default.fileExists(atPath: newOnly.old.path), "the old folder is not created")

            let neither = (old: root.appendingPathComponent("d/old"), new: root.appendingPathComponent("d/new"))
            try expectEqual(SupportFolderMigration.run(legacy: neither.old, current: neither.new), .leftAlone)
            try expect(!FileManager.default.fileExists(atPath: neither.new.path), "nothing is created")
        },
        Check(name: "Support folders resolve to the new name and the old name") {
            try expect(AppDirectories.support().path.hasSuffix("/Application Support/Tickwise"), AppDirectories.support().path)
            try expect(AppDirectories.legacySupport().path.hasSuffix("/Application Support/\(LegacyNames.supportFolder)"), AppDirectories.legacySupport().path)
        },
        Check(name: "Preferences are copied only when the new domain has none of our keys") {
            let legacy: Set<String> = ["agentCommand", "agentChoices", "agentLastSessions", "chartPreferences", "NSWindow Frame main", "NSSplitView Subview Frames x"]
            try expectEqual(DefaultsMigration.keysToCopy(currentKeys: [], legacyKeys: legacy), ["agentCommand", "agentChoices", "agentLastSessions", "chartPreferences"])
            try expectEqual(DefaultsMigration.keysToCopy(currentKeys: [], legacyKeys: ["chartPreferences", "NSWindow Frame main"]), ["chartPreferences"])
            try expectEqual(DefaultsMigration.keysToCopy(currentKeys: [], legacyKeys: ["NSWindow Frame main"]), [])
            try expectEqual(DefaultsMigration.keysToCopy(currentKeys: [], legacyKeys: []), [])
            for owned in PreferenceKeys.carriedOver {
                try expectEqual(DefaultsMigration.keysToCopy(currentKeys: [owned], legacyKeys: legacy), [])
            }
            try expectEqual(PreferenceKeys.carriedOver.count, 4)
        },
        Check(name: "Preferences copy keeps values intact, skips window frames, never overwrites and is repeatable") {
            let sessions = ["/old/path/agent-workspace": "session-1"]
            let chart = Data("{\"indicators\":[\"ema20\"],\"style\":\"candles\"}".utf8)
            let legacy: [String: Any] = ["agentLastSessions": sessions, "chartPreferences": chart, "agentCommand": "my-agent", "NSWindow Frame main": "0 0 100 100"]

            let fresh = MemoryPreferences()
            try expectEqual(Set(DefaultsMigration.run(into: fresh, legacyValues: legacy)), ["agentLastSessions", "chartPreferences", "agentCommand"])
            try expectEqual(fresh.value(forKey: "agentLastSessions") as? [String: String], sessions)
            try expectEqual(fresh.value(forKey: "chartPreferences") as? Data, chart)
            try expectEqual(fresh.value(forKey: "agentCommand") as? String, "my-agent")
            try expect(!fresh.hasValue(forKey: "NSWindow Frame main"), "window frames stay behind")
            try expectEqual(DefaultsMigration.run(into: fresh, legacyValues: legacy), [])

            let used = MemoryPreferences(["agentCommand": "chosen-in-new-app"])
            try expectEqual(DefaultsMigration.run(into: used, legacyValues: legacy), [])
            try expectEqual(used.value(forKey: "agentCommand") as? String, "chosen-in-new-app")
            try expect(!used.hasValue(forKey: "chartPreferences"), "nothing else is pulled across")

            let nothingToCarry = MemoryPreferences()
            try expectEqual(DefaultsMigration.run(into: nothingToCarry, legacyValues: [:]), [])
        },
        Check(name: "Keychain source order table: new item first, then the old one, never a retired one") {
            try expectEqual(CredentialVault.source(currentExists: true, legacyExists: true, legacyRetired: false), .current)
            try expectEqual(CredentialVault.source(currentExists: true, legacyExists: false, legacyRetired: false), .current)
            try expectEqual(CredentialVault.source(currentExists: true, legacyExists: true, legacyRetired: true), .current)
            try expectEqual(CredentialVault.source(currentExists: false, legacyExists: true, legacyRetired: false), .legacy)
            try expectEqual(CredentialVault.source(currentExists: false, legacyExists: true, legacyRetired: true), .none)
            try expectEqual(CredentialVault.source(currentExists: false, legacyExists: false, legacyRetired: false), .none)
            try expectEqual(CredentialVault.source(currentExists: false, legacyExists: false, legacyRetired: true), .none)
        },
        Check(name: "Keychain fallback reads the new item without opening the old one") {
            let current = MemoryCredentials("new", holding: newKey)
            let legacy = MemoryCredentials("old", holding: oldKey)
            let vault = CredentialVault(current: current, legacy: legacy, retirement: LegacyKeyRetirement(preferences: MemoryPreferences()))
            try expectEqual(vault.load(), newKey)
            try expect(!legacy.calls.contains("old.load"), "the old item is never read: \(legacy.calls)")
            try expectEqual(legacy.holding, oldKey)
        },
        Check(name: "Keychain fallback copies the old item under the new service once, keeps the old item and retires it") {
            let current = MemoryCredentials("new")
            let legacy = MemoryCredentials("old", holding: oldKey)
            let preferences = MemoryPreferences()
            let vault = CredentialVault(current: current, legacy: legacy, retirement: LegacyKeyRetirement(preferences: preferences))
            try expect(vault.exists(), "an old key counts as a saved key")
            try expect(!legacy.calls.contains("old.load"), "asking whether a key exists never reads the secret")
            try expectEqual(vault.load(), oldKey)
            try expectEqual(current.holding, oldKey)
            try expectEqual(legacy.holding, oldKey)
            try expect(!legacy.calls.contains("old.delete"), "the old item is never deleted")
            try expect(preferences.flag(forKey: PreferenceKeys.legacyAlpacaKeyRetired), "the old item is retired after the copy")
            let readsBefore = legacy.calls.filter { $0 == "old.load" }.count
            try expectEqual(vault.load(), oldKey)
            try expectEqual(legacy.calls.filter { $0 == "old.load" }.count, readsBefore)
        },
        Check(name: "Keychain fallback does not resurrect an old key the user removed, and an empty keychain answers nothing") {
            let current = MemoryCredentials("new")
            let legacy = MemoryCredentials("old", holding: oldKey)
            let vault = CredentialVault(current: current, legacy: legacy, retirement: LegacyKeyRetirement(preferences: MemoryPreferences()))
            try expectEqual(vault.load(), oldKey)
            try vault.delete()
            try expect(!vault.exists(), "a removed key stays removed")
            try expect(vault.load() == nil, "and does not come back from the old item")
            try expectEqual(legacy.holding, oldKey)

            let removedFirst = MemoryCredentials("new")
            let untouched = MemoryCredentials("old", holding: oldKey)
            let second = CredentialVault(current: removedFirst, legacy: untouched, retirement: LegacyKeyRetirement(preferences: MemoryPreferences()))
            try second.delete()
            try expect(second.load() == nil, "removing before ever reading also retires the old item")

            let empty = CredentialVault(current: MemoryCredentials("new"), legacy: MemoryCredentials("old"), retirement: LegacyKeyRetirement(preferences: MemoryPreferences()))
            try expect(!empty.exists(), "no key anywhere")
            try expect(empty.load() == nil, "no key anywhere")
            try empty.save(newKey)
            try expectEqual(empty.load(), newKey)
        },
    ]
}
