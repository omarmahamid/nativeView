import Foundation

public struct ToolSummary: Sendable, Equatable {
    public let word: String
    public let detail: String

    public init(word: String, detail: String) {
        self.word = word
        self.detail = detail
    }
}

public struct ToolField: Sendable, Equatable {
    public let label: String
    public let value: String
    public let isCode: Bool

    public init(label: String, value: String, isCode: Bool) {
        self.label = label
        self.value = value
        self.isCode = isCode
    }
}

public enum ToolOutput {
    public static func stripFence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .newlines)
        var lines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.count >= 2, let first = lines.first, let last = lines.last else { return text }
        guard first.hasPrefix("```"), !first.dropFirst(3).contains("`"), last.trimmingCharacters(in: .whitespaces) == "```" else { return text }
        lines.removeFirst()
        lines.removeLast()
        return lines.joined(separator: "\n")
    }
}

extension ToolCallItem {
    public var inputDescription: String? {
        for key in ["description", "command_description"] {
            if let text = input?[key]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }

    public var summary: ToolSummary {
        let word = Self.word(name: toolName, kind: kind)
        let detail = inputDescription ?? mcpArguments ?? Self.trimmed(title, leading: word)
        return ToolSummary(word: word, detail: Self.oneLine(detail))
    }

    public var inputFields: [ToolField] {
        guard let input else { return [] }
        guard case .object(let fields) = input else {
            return [ToolField(label: "input", value: Self.plain(input), isCode: true)]
        }
        let code = fields.keys.contains("command") ? ["command"] : []
        let rest = fields.keys.filter { $0 != "command" }.sorted()
        return (code + rest).compactMap { key in
            guard let value = fields[key] else { return nil }
            return ToolField(label: key, value: Self.plain(value), isCode: key == "command")
        }
    }

    public var output: String {
        let texts = content.compactMap { content -> String? in
            guard let text = content.displayText, !text.isEmpty else { return nil }
            return ToolOutput.stripFence(text)
        }
        let joined = texts.joined(separator: "\n")
        if let description = inputDescription, joined.trimmingCharacters(in: .whitespacesAndNewlines) == description { return "" }
        return joined
    }

    private var mcpArguments: String? {
        guard Self.isMcp(toolName), case .object(let fields)? = input, !fields.isEmpty else { return nil }
        return fields.keys.sorted().compactMap { key in fields[key].map { "\(key) \(Self.plain($0))" } }.joined(separator: ", ")
    }

    static func isMcp(_ name: String?) -> Bool {
        name?.hasPrefix("mcp__") == true
    }

    static func word(name: String?, kind: ToolKind) -> String {
        if let name, isMcp(name) {
            let parts = name.components(separatedBy: "__")
            return parts.count >= 3 ? parts[2...].joined(separator: "__") : name
        }
        switch kind {
        case .read: return "Read"
        case .edit: return "Edit"
        case .delete: return "Delete"
        case .move: return "Move"
        case .search: return "Search"
        case .execute: return "Bash"
        case .think: return "Think"
        case .fetch: return "Fetch"
        case .switchMode: return "Mode"
        case .other: return name ?? "Tool"
        }
    }

    static func trimmed(_ title: String, leading word: String) -> String {
        let prefix = word + " "
        guard title.hasPrefix(prefix), title.count > prefix.count else { return title }
        return String(title.dropFirst(prefix.count))
    }

    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func plain(_ value: JSONValue) -> String {
        switch value {
        case .string(let text): text
        case .number(let number): number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
        case .bool(let flag): flag ? "true" : "false"
        case .null: "null"
        case .array, .object: value.compactText
        }
    }
}

extension PermissionPrompt {
    public var summary: ToolSummary {
        let word = ToolCallItem.word(name: nil, kind: kind ?? .other)
        var detail = title
        for key in ["description", "command_description"] {
            if let text = input?[key]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                detail = text
                break
            }
        }
        return ToolSummary(word: word, detail: ToolCallItem.oneLine(ToolCallItem.trimmed(detail, leading: word)))
    }
}
