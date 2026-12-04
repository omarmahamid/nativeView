import AgentClient
import Foundation

enum AgentComposerChecks {
    static func action(_ key: ComposerKey, shift: Bool = false, empty: Bool = false, running: Bool = false, permission: Bool = false, menu: Bool = false, recalling: Bool = false) -> ComposerAction {
        ComposerKeys.action(for: key, shift: shift, in: ComposerContext(draftIsEmpty: empty, running: running, permissionPending: permission, menuOpen: menu, recalling: recalling))
    }

    static let all: [Check] = [
        Check(name: "Composer submits trimmed text, switches Attach chart off after each send and ignores blank drafts") {
            var composer = ComposerState()
            composer.draft = "   \n "
            try expect(composer.submit() == nil, "blank draft is not a submission")
            composer.attachChart = true
            composer.draft = "  whats up ?  "
            let first = try require(composer.submit(), "submission")
            try expectEqual(first, ComposerState.Submission(text: "whats up ?", attachChart: true))
            try expect(composer.draft.isEmpty && !composer.attachChart, "draft cleared and attach switched off")
            composer.draft = "again"
            try expectEqual(composer.submit(), ComposerState.Submission(text: "again", attachChart: false))
            let analysis = ComposerState.analysis()
            try expect(analysis.attachChart && analysis.text.hasPrefix("Analyze this chart"), "analysis carries the chart")
        },
        Check(name: "Up recalls earlier prompts only from an empty field and Down walks back to empty") {
            var composer = ComposerState()
            composer.recallPrevious()
            try expectEqual(composer.draft, "")
            for text in ["one", "two", "two", "three"] {
                composer.draft = text
                _ = composer.submit()
            }
            try expectEqual(composer.sent, ["one", "two", "three"])
            composer.draft = "typing"
            composer.recallPrevious()
            try expectEqual(composer.draft, "typing")
            composer.draft = ""
            composer.recallPrevious()
            try expectEqual(composer.draft, "three")
            composer.recallPrevious()
            try expectEqual(composer.draft, "two")
            composer.recallPrevious()
            composer.recallPrevious()
            try expectEqual(composer.draft, "one")
            composer.recallNext()
            try expectEqual(composer.draft, "two")
            composer.recallNext()
            composer.recallNext()
            try expectEqual(composer.draft, "")
            try expect(!composer.isRecalling, "recall ends past the newest entry")
            composer.restore("queued text")
            try expectEqual(composer.draft, "queued text")
            composer.restore("older")
            try expectEqual(composer.draft, "older\nqueued text")
        },
        Check(name: "Shift-Return inserts the newline at the cursor, replaces a selection and clamps a bad range") {
            let middle = ComposerState.insertNewline(into: "hello world", selection: NSRange(location: 5, length: 0))
            try expectEqual(middle.text, "hello\n world")
            try expectEqual(middle.cursor, 6)
            let replaced = ComposerState.insertNewline(into: "hello world", selection: NSRange(location: 5, length: 1))
            try expectEqual(replaced.text, "hello\nworld")
            try expectEqual(replaced.cursor, 6)
            try expectEqual(ComposerState.insertNewline(into: "abc", selection: NSRange(location: 0, length: 0)).text, "\nabc")
            try expectEqual(ComposerState.insertNewline(into: "abc", selection: NSRange(location: 3, length: 0)).text, "abc\n")
            let wild = ComposerState.insertNewline(into: "abc", selection: NSRange(location: 99, length: 5))
            try expectEqual(wild.text, "abc\n")
            try expectEqual(wild.cursor, 4)
            let emoji = ComposerState.insertNewline(into: "a😀b", selection: NSRange(location: 3, length: 0))
            try expectEqual(emoji.text, "a😀\nb")
            try expectEqual(emoji.cursor, 4)
            try expectEqual(ComposerState.insertNewline(into: "", selection: NSRange(location: 0, length: 0)).text, "\n")
        },
        Check(name: "Composer keys: Return sends, Shift-Return breaks the line, Escape cancels a running turn, Up recalls") {
            try expectEqual(action(.returnKey), .send)
            try expectEqual(action(.returnKey, shift: true), .insertNewline)
            try expectEqual(action(.escape, running: true), .cancelTurn)
            try expectEqual(action(.escape), .passThrough)
            try expectEqual(action(.up, empty: true), .recallPrevious)
            try expectEqual(action(.up, empty: false), .passThrough)
            try expectEqual(action(.up, empty: false, recalling: true), .recallPrevious)
            try expectEqual(action(.down, recalling: true), .recallNext)
            try expectEqual(action(.down), .passThrough)
            try expectEqual(action(.tab), .passThrough)
        },
        Check(name: "Composer keys: the slash menu and a pending permission take the keys first") {
            try expectEqual(action(.up, menu: true), .menuPrevious)
            try expectEqual(action(.down, menu: true), .menuNext)
            try expectEqual(action(.tab, menu: true), .menuAccept)
            try expectEqual(action(.returnKey, menu: true), .menuAccept)
            try expectEqual(action(.escape, running: true, menu: true), .menuDismiss)
            try expectEqual(action(.returnKey, empty: true, permission: true), .answerAllow)
            try expectEqual(action(.returnKey, empty: false, permission: true), .send)
            try expectEqual(action(.escape, running: true, permission: true), .answerReject)
            try expectEqual(action(.returnKey, shift: true, empty: true, permission: true), .insertNewline)
        },
        Check(name: "Permission shortcuts pick the first allow-once option and the first reject option in the order given") {
            let both = PermissionPrompt(id: .int(1), title: "Run", kind: .execute, input: nil, options: [
                PermissionOption(optionId: "always", name: "Always", kind: .allowAlways),
                PermissionOption(optionId: "once", name: "Once", kind: .allowOnce),
                PermissionOption(optionId: "no-always", name: "Never", kind: .rejectAlways),
                PermissionOption(optionId: "no", name: "No", kind: .rejectOnce),
            ])
            try expectEqual(both.allowChoice?.optionId, "once")
            try expectEqual(both.rejectChoice?.optionId, "no-always")
            let onlyAlways = PermissionPrompt(id: .int(2), title: "Run", kind: nil, input: nil, options: [PermissionOption(optionId: "a", name: "A", kind: .allowAlways), PermissionOption(optionId: "x", name: "X", kind: .other)])
            try expectEqual(onlyAlways.allowChoice?.optionId, "a")
            try expect(onlyAlways.rejectChoice == nil, "no reject option, no shortcut")
        },
    ]
}
