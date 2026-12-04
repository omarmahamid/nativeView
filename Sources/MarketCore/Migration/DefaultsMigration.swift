import Foundation

public enum DefaultsMigration {
    public static func keysToCopy(currentKeys: Set<String>, legacyKeys: Set<String>) -> [String] {
        let owned = PreferenceKeys.carriedOver
        guard !owned.contains(where: currentKeys.contains) else { return [] }
        return owned.filter(legacyKeys.contains)
    }

    @discardableResult
    public static func run(into preferences: any PreferenceStore, legacyValues: [String: Any]) -> [String] {
        let currentKeys = Set(PreferenceKeys.carriedOver.filter(preferences.hasValue))
        let keys = keysToCopy(currentKeys: currentKeys, legacyKeys: Set(legacyValues.keys))
        for key in keys {
            if let value = legacyValues[key] { preferences.store(value, forKey: key) }
        }
        return keys
    }
}
