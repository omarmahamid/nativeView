import Foundation

public enum RequestID: Codable, Sendable, Hashable {
    case int(Int)
    case string(String)

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else {
            self = .string(try container.decode(String.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .int(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        }
    }
}

public struct RPCError: Codable, Sendable, Hashable, Error {
    public static let authRequired = -32000
    public static let methodNotFound = -32601
    public static let invalidParams = -32602

    public let code: Int
    public let message: String
    public let data: JSONValue?

    public init(code: Int, message: String, data: JSONValue? = nil) {
        self.code = code
        self.message = message
        self.data = data
    }
}

public enum InboundMessage: Sendable {
    case request(id: RequestID, method: String, params: JSONValue?)
    case notification(method: String, params: JSONValue?)
    case response(id: RequestID, result: JSONValue)
    case failure(id: RequestID, error: RPCError)

    private struct Envelope: Decodable {
        let id: RequestID?
        let method: String?
        let params: JSONValue?
        let result: JSONValue?
        let error: RPCError?
    }

    public static func parse(_ line: String) -> InboundMessage? {
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: Data(line.utf8)) else { return nil }
        switch (envelope.id, envelope.method) {
        case (let id?, let method?):
            return .request(id: id, method: method, params: envelope.params)
        case (nil, let method?):
            return .notification(method: method, params: envelope.params)
        case (let id?, nil):
            if let error = envelope.error { return .failure(id: id, error: error) }
            return .response(id: id, result: envelope.result ?? .null)
        case (nil, nil):
            return nil
        }
    }
}
