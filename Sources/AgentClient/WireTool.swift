import Foundation

public enum ToolKind: String, LenientToken {
    case read, edit, delete, move, search, execute, think, fetch
    case switchMode = "switch_mode"
    case other

    static var fallback: ToolKind { .other }
}

public enum ToolCallStatus: String, LenientToken {
    case pending
    case inProgress = "in_progress"
    case completed, failed
    case unknown

    static var fallback: ToolCallStatus { .unknown }
}

public struct ToolCallLocation: Codable, Sendable, Hashable {
    public let path: String
    public let line: Int?
}

public enum ToolCallContent: Sendable, Hashable {
    case content(ContentBlock)
    case diff(path: String, oldText: String?, newText: String)
    case terminal(String)
    case unknown(String)

    public var displayText: String? {
        switch self {
        case .content(let block): block.displayText
        case .diff(let path, _, let newText): "\(path)\n\(newText)"
        case .terminal(let id): "terminal \(id)"
        case .unknown: nil
        }
    }
}

extension ToolCallContent: Decodable {
    private enum Key: String, CodingKey {
        case type, content, path, oldText, newText, terminalId
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "content":
            self = .content(try container.decode(ContentBlock.self, forKey: .content))
        case "diff":
            self = .diff(
                path: try container.decode(String.self, forKey: .path),
                oldText: try? container.decodeIfPresent(String.self, forKey: .oldText),
                newText: try container.decode(String.self, forKey: .newText)
            )
        case "terminal":
            self = .terminal(try container.decode(String.self, forKey: .terminalId))
        default:
            self = .unknown(type)
        }
    }
}

enum ToolName {
    private enum Key: String, CodingKey {
        case name, meta = "_meta"
    }

    private enum MetaKey: String, CodingKey {
        case claudeCode
    }

    private enum VendorKey: String, CodingKey {
        case toolName
    }

    static func read(from decoder: any Decoder) -> String? {
        guard let container = try? decoder.container(keyedBy: Key.self) else { return nil }
        if let name = container.text(forKey: .name), !name.isEmpty { return name }
        let meta = try? container.nestedContainer(keyedBy: MetaKey.self, forKey: .meta)
        let vendor = try? meta?.nestedContainer(keyedBy: VendorKey.self, forKey: .claudeCode)
        return vendor?.text(forKey: .toolName)
    }
}

public struct ToolCall: Decodable, Sendable, Hashable {
    public let toolCallId: String
    public let toolName: String?
    public let title: String
    public let kind: ToolKind?
    public let status: ToolCallStatus?
    public let content: [ToolCallContent]
    public let locations: [ToolCallLocation]
    public let rawInput: JSONValue?
    public let rawOutput: JSONValue?

    private enum Key: String, CodingKey {
        case toolCallId, title, kind, status, content, locations, rawInput, rawOutput
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        toolCallId = try container.decode(String.self, forKey: .toolCallId)
        toolName = ToolName.read(from: decoder)
        title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? "Tool call"
        kind = try? container.decodeIfPresent(ToolKind.self, forKey: .kind)
        status = try? container.decodeIfPresent(ToolCallStatus.self, forKey: .status)
        content = (try? container.decodeIfPresent([ToolCallContent].self, forKey: .content)) ?? []
        locations = (try? container.decodeIfPresent([ToolCallLocation].self, forKey: .locations)) ?? []
        rawInput = try? container.decodeIfPresent(JSONValue.self, forKey: .rawInput)
        rawOutput = try? container.decodeIfPresent(JSONValue.self, forKey: .rawOutput)
    }
}

public struct ToolCallUpdate: Decodable, Sendable, Hashable {
    public let toolCallId: String
    public let toolName: String?
    public let title: String?
    public let kind: ToolKind?
    public let status: ToolCallStatus?
    public let content: [ToolCallContent]?
    public let rawInput: JSONValue?
    public let rawOutput: JSONValue?

    private enum Key: String, CodingKey {
        case toolCallId, title, kind, status, content, rawInput, rawOutput
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        toolCallId = try container.decode(String.self, forKey: .toolCallId)
        toolName = ToolName.read(from: decoder)
        title = try? container.decodeIfPresent(String.self, forKey: .title)
        kind = try? container.decodeIfPresent(ToolKind.self, forKey: .kind)
        status = try? container.decodeIfPresent(ToolCallStatus.self, forKey: .status)
        content = try? container.decodeIfPresent([ToolCallContent].self, forKey: .content)
        rawInput = try? container.decodeIfPresent(JSONValue.self, forKey: .rawInput)
        rawOutput = try? container.decodeIfPresent(JSONValue.self, forKey: .rawOutput)
    }
}
