import Foundation

public protocol PreferenceStore: AnyObject {
    func hasValue(forKey key: String) -> Bool
    func flag(forKey key: String) -> Bool
    func store(_ value: Any, forKey key: String)
}

extension UserDefaults: PreferenceStore {
    public func hasValue(forKey key: String) -> Bool { object(forKey: key) != nil }
    public func flag(forKey key: String) -> Bool { bool(forKey: key) }
    public func store(_ value: Any, forKey key: String) { set(value, forKey: key) }
}
