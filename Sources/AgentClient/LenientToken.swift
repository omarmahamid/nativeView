import Foundation

protocol LenientToken: RawRepresentable<String>, Codable, Sendable, Hashable {
    static var fallback: Self { get }
}

extension LenientToken {
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? Self.fallback
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
