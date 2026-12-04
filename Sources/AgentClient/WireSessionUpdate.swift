import Foundation

public enum PlanEntryStatus: String, LenientToken {
    case pending
    case inProgress = "in_progress"
    case completed
    case unknown

    static var fallback: PlanEntryStatus { .unknown }
}

public enum PlanEntryPriority: String, LenientToken {
    case high, medium, low, unknown

    static var fallback: PlanEntryPriority { .unknown }
}

public struct PlanEntry: Decodable, Sendable, Hashable {
    public let content: String
    public let priority: PlanEntryPriority
    public let status: PlanEntryStatus

    public init(content: String, priority: PlanEntryPriority = .medium, status: PlanEntryStatus = .pending) {
        self.content = content
        self.priority = priority
        self.status = status
    }

    private enum Key: String, CodingKey {
        case content, priority, status
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        content = try container.decode(String.self, forKey: .content)
        priority = (try? container.decodeIfPresent(PlanEntryPriority.self, forKey: .priority)) ?? .unknown
        status = (try? container.decodeIfPresent(PlanEntryStatus.self, forKey: .status)) ?? .unknown
    }
}

public enum NoticeSeverity: String, LenientToken {
    case info, warning, error, other

    static var fallback: NoticeSeverity { .other }
}

public enum SessionUpdate: Sendable, Hashable {
    case userMessage(ContentBlock)
    case agentMessage(ContentBlock)
    case agentThought(ContentBlock)
    case toolCall(ToolCall)
    case toolCallUpdate(ToolCallUpdate)
    case plan([PlanEntry])
    case notice(severity: NoticeSeverity, title: String)
    case availableCommands([AgentCommand])
    case currentMode(String)
    case configOptions([ConfigOption])
    case sessionInfo(title: String?)
    case usage(ContextUsage)
    case unknown(String)
}

extension SessionUpdate: Decodable {
    private enum Key: String, CodingKey {
        case sessionUpdate, content, entries, severity, title, availableCommands, currentModeId, configOptions
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let kind = try container.decode(String.self, forKey: .sessionUpdate)
        switch kind {
        case "user_message_chunk":
            self = .userMessage(try container.decode(ContentBlock.self, forKey: .content))
        case "agent_message_chunk":
            self = .agentMessage(try container.decode(ContentBlock.self, forKey: .content))
        case "agent_thought_chunk":
            self = .agentThought(try container.decode(ContentBlock.self, forKey: .content))
        case "tool_call":
            self = .toolCall(try ToolCall(from: decoder))
        case "tool_call_update":
            self = .toolCallUpdate(try ToolCallUpdate(from: decoder))
        case "plan":
            self = .plan(try container.decode([PlanEntry].self, forKey: .entries))
        case "notice":
            self = .notice(
                severity: (try? container.decodeIfPresent(NoticeSeverity.self, forKey: .severity)) ?? .info,
                title: try container.decode(String.self, forKey: .title)
            )
        case "available_commands_update":
            self = .availableCommands(container.lossy(AgentCommand.self, forKey: .availableCommands))
        case "current_mode_update":
            self = .currentMode(try container.decode(String.self, forKey: .currentModeId))
        case "config_option_update":
            self = .configOptions(container.lossy(ConfigOption.self, forKey: .configOptions))
        case "session_info_update":
            self = .sessionInfo(title: container.text(forKey: .title))
        case "usage_update":
            self = .usage(try ContextUsage(from: decoder))
        default:
            self = .unknown(kind)
        }
    }
}

public struct SessionNotification: Decodable, Sendable, Hashable {
    public let sessionId: String
    public let update: SessionUpdate
}
