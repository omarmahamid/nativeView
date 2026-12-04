import Foundation

struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

extension KeyedDecodingContainer {
    func lossy<Value: Decodable>(_ type: Value.Type, forKey key: Key) -> [Value] {
        let items = (try? decodeIfPresent([Lossy<Value>].self, forKey: key)) ?? []
        return items.compactMap(\.value)
    }

    func text(forKey key: Key) -> String? {
        try? decodeIfPresent(String.self, forKey: key)
    }
}
