import Foundation

public protocol CredentialStoring: Sendable {
    func exists() -> Bool
    func load() -> AlpacaCredentials?
    func save(_ credentials: AlpacaCredentials) throws
    func delete() throws
}

extension KeychainCredentialStore: CredentialStoring {}

public struct LegacyKeyRetirement: @unchecked Sendable {
    private let preferences: any PreferenceStore

    public init(preferences: any PreferenceStore = UserDefaults.standard) {
        self.preferences = preferences
    }

    public var isRetired: Bool { preferences.flag(forKey: PreferenceKeys.legacyAlpacaKeyRetired) }

    public func retire() {
        preferences.store(true, forKey: PreferenceKeys.legacyAlpacaKeyRetired)
    }
}

public struct CredentialVault: Sendable {
    public enum Source: Equatable, Sendable {
        case current
        case legacy
        case none
    }

    private let current: any CredentialStoring
    private let legacy: any CredentialStoring
    private let retirement: LegacyKeyRetirement

    public init(current: any CredentialStoring, legacy: any CredentialStoring, retirement: LegacyKeyRetirement = LegacyKeyRetirement()) {
        self.current = current
        self.legacy = legacy
        self.retirement = retirement
    }

    public static var standard: CredentialVault {
        CredentialVault(current: KeychainCredentialStore(), legacy: KeychainCredentialStore(service: LegacyNames.keychainService))
    }

    public static func source(currentExists: Bool, legacyExists: Bool, legacyRetired: Bool) -> Source {
        if currentExists { return .current }
        return legacyExists && !legacyRetired ? .legacy : .none
    }

    public func exists() -> Bool {
        resolveSource() != .none
    }

    public func load() -> AlpacaCredentials? {
        switch resolveSource() {
        case .current:
            return current.load()
        case .legacy:
            guard let credentials = legacy.load() else { return nil }
            if (try? current.save(credentials)) != nil { retirement.retire() }
            return credentials
        case .none:
            return nil
        }
    }

    public func save(_ credentials: AlpacaCredentials) throws {
        try current.save(credentials)
    }

    public func delete() throws {
        try current.delete()
        retirement.retire()
    }

    private func resolveSource() -> Source {
        Self.source(currentExists: current.exists(), legacyExists: legacy.exists(), legacyRetired: retirement.isRetired)
    }
}
