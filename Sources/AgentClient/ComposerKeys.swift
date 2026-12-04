import Foundation

public enum ComposerKey: Sendable, Equatable {
    case returnKey, escape, up, down, tab
}

public enum ComposerAction: Sendable, Equatable {
    case send
    case insertNewline
    case answerAllow
    case answerReject
    case cancelTurn
    case recallPrevious
    case recallNext
    case menuPrevious
    case menuNext
    case menuAccept
    case menuDismiss
    case passThrough
}

public struct ComposerContext: Sendable, Equatable {
    public var draftIsEmpty: Bool
    public var running: Bool
    public var permissionPending: Bool
    public var menuOpen: Bool
    public var recalling: Bool

    public init(draftIsEmpty: Bool, running: Bool = false, permissionPending: Bool = false, menuOpen: Bool = false, recalling: Bool = false) {
        self.draftIsEmpty = draftIsEmpty
        self.running = running
        self.permissionPending = permissionPending
        self.menuOpen = menuOpen
        self.recalling = recalling
    }
}

public enum ComposerKeys {
    public static func action(for key: ComposerKey, shift: Bool, in context: ComposerContext) -> ComposerAction {
        if context.menuOpen {
            switch key {
            case .up: return .menuPrevious
            case .down: return .menuNext
            case .tab: return .menuAccept
            case .returnKey where !shift: return .menuAccept
            case .escape: return .menuDismiss
            case .returnKey: return .insertNewline
            }
        }
        switch key {
        case .returnKey:
            if shift { return .insertNewline }
            return context.permissionPending && context.draftIsEmpty ? .answerAllow : .send
        case .escape:
            if context.permissionPending { return .answerReject }
            return context.running ? .cancelTurn : .passThrough
        case .up:
            return context.draftIsEmpty || context.recalling ? .recallPrevious : .passThrough
        case .down:
            return context.recalling ? .recallNext : .passThrough
        case .tab:
            return .passThrough
        }
    }
}

extension PermissionPrompt {
    public var allowChoice: PermissionOption? {
        options.first { $0.kind == .allowOnce } ?? options.first { $0.kind.isAllow }
    }

    public var rejectChoice: PermissionOption? {
        options.first { $0.kind.isReject }
    }
}
