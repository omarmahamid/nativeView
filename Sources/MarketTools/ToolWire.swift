import Foundation

public struct ToolRequest: Codable, Sendable, Equatable {
    public let tool: String
    public let arguments: ToolJSON

    public init(tool: String, arguments: ToolJSON = .null) {
        self.tool = tool
        self.arguments = arguments
    }

    public init(line: Data) throws {
        self = try JSONDecoder().decode(ToolRequest.self, from: line)
    }

    public func line() throws -> Data {
        try JSONEncoder().encode(self) + Data([UInt8(ascii: "\n")])
    }

    private enum CodingKeys: String, CodingKey {
        case tool, arguments
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tool = try container.decode(String.self, forKey: .tool)
        arguments = try container.decodeIfPresent(ToolJSON.self, forKey: .arguments) ?? .null
    }
}

public enum ToolResponse: Sendable, Equatable {
    case ok(String)
    case error(String)

    public var text: String {
        switch self {
        case .ok(let text), .error(let text): text
        }
    }

    public var isError: Bool {
        if case .error = self { return true }
        return false
    }

    public init(line: Data) throws {
        self = try JSONDecoder().decode(ToolResponse.self, from: line)
    }

    public func line() throws -> Data {
        try JSONEncoder().encode(self) + Data([UInt8(ascii: "\n")])
    }
}

extension ToolResponse: Codable {
    private enum Keys: String, CodingKey {
        case ok, text
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let text = try container.decode(String.self, forKey: .text)
        self = try container.decode(Bool.self, forKey: .ok) ? .ok(text) : .error(text)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(!isError, forKey: .ok)
        try container.encode(text, forKey: .text)
    }
}
