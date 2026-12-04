import Foundation

public struct ToolCallItem: Sendable, Equatable {
    public let toolCallId: String
    public var toolName: String?
    public var title: String
    public var kind: ToolKind
    public var status: ToolCallStatus
    public var content: [ToolCallContent]
    public var input: JSONValue?

    public var detail: String {
        content.compactMap(\.displayText).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

public enum TranscriptKind: Sendable, Equatable {
    case user(String)
    case attachment(String)
    case agent(String)
    case thought(String)
    case tool(ToolCallItem)
    case plan([PlanEntry])
    case notice(NoticeSeverity, String)
}

public struct TranscriptItem: Identifiable, Sendable, Equatable {
    public let id: Int
    public var kind: TranscriptKind
}

public struct Transcript: Sendable, Equatable {
    public private(set) var items: [TranscriptItem] = []
    private var nextID = 0

    public init() {}

    public mutating func appendUser(_ text: String, attachment: String? = nil) {
        append(.user(text))
        if let attachment { append(.attachment(attachment)) }
    }

    public var firstPrompt: String? {
        for item in items {
            if case .user(let text) = item.kind { return text }
        }
        return nil
    }

    public mutating func appendNotice(_ text: String, severity: NoticeSeverity = .info) {
        append(.notice(severity, text))
    }

    public mutating func apply(_ update: SessionUpdate, replaying: Bool = false) {
        switch update {
        case .agentMessage(let block):
            extendOpenMessage(with: block.displayText, thought: false)
        case .agentThought(let block):
            extendOpenMessage(with: block.displayText, thought: true)
        case .toolCall(let call):
            applyToolCall(call)
        case .toolCallUpdate(let patch):
            applyToolCallUpdate(patch)
        case .plan(let entries):
            replacePlan(entries)
        case .notice(let severity, let title):
            appendNotice(title, severity: severity)
        case .userMessage(let block):
            if replaying { replayUser(block) }
        case .availableCommands, .currentMode, .configOptions, .sessionInfo, .usage, .unknown:
            break
        }
    }

    private mutating func append(_ kind: TranscriptKind) {
        items.append(TranscriptItem(id: nextID, kind: kind))
        nextID += 1
    }

    private mutating func replayUser(_ block: ContentBlock) {
        switch block {
        case .text(let text): extendOpenUser(with: text)
        case .resource(let resource): append(.attachment(resource.uri.split(separator: "/").last.map(String.init) ?? "attachment"))
        case .resourceLink(let link): append(.attachment(link.name))
        case .image, .audio, .unknown: append(.attachment(block.displayText))
        }
    }

    private mutating func extendOpenUser(with text: String) {
        guard !text.isEmpty else { return }
        if let last = items.indices.last, case .user(let existing) = items[last].kind {
            items[last].kind = .user(existing + text)
        } else {
            append(.user(text))
        }
    }

    private mutating func extendOpenMessage(with text: String, thought: Bool) {
        guard !text.isEmpty else { return }
        if let last = items.indices.last {
            switch (items[last].kind, thought) {
            case (.agent(let existing), false):
                items[last].kind = .agent(existing + text)
                return
            case (.thought(let existing), true):
                items[last].kind = .thought(existing + text)
                return
            default:
                break
            }
        }
        append(thought ? .thought(text) : .agent(text))
    }

    private mutating func applyToolCall(_ call: ToolCall) {
        let item = ToolCallItem(
            toolCallId: call.toolCallId,
            toolName: call.toolName,
            title: call.title,
            kind: call.kind ?? .other,
            status: call.status ?? .pending,
            content: call.content,
            input: call.rawInput
        )
        if let index = toolIndex(call.toolCallId) {
            items[index].kind = .tool(item)
        } else {
            append(.tool(item))
        }
    }

    private mutating func applyToolCallUpdate(_ patch: ToolCallUpdate) {
        guard let index = toolIndex(patch.toolCallId), case .tool(var item) = items[index].kind else {
            append(.tool(ToolCallItem(
                toolCallId: patch.toolCallId,
                toolName: patch.toolName,
                title: patch.title ?? "Tool call",
                kind: patch.kind ?? .other,
                status: patch.status ?? .pending,
                content: patch.content ?? [],
                input: patch.rawInput
            )))
            return
        }
        if let name = patch.toolName { item.toolName = name }
        if let title = patch.title { item.title = title }
        if let kind = patch.kind { item.kind = kind }
        if let status = patch.status { item.status = status }
        if let content = patch.content { item.content = content }
        if let input = patch.rawInput { item.input = input }
        items[index].kind = .tool(item)
    }

    private mutating func replacePlan(_ entries: [PlanEntry]) {
        for index in items.indices.reversed() {
            switch items[index].kind {
            case .plan:
                items[index].kind = .plan(entries)
                return
            case .user:
                append(.plan(entries))
                return
            default:
                continue
            }
        }
        append(.plan(entries))
    }

    private func toolIndex(_ toolCallId: String) -> Int? {
        items.firstIndex { item in
            if case .tool(let existing) = item.kind { return existing.toolCallId == toolCallId }
            return false
        }
    }
}
