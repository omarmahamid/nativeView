import Foundation

public struct ComposerState: Sendable, Equatable {
    public struct Submission: Sendable, Equatable {
        public let text: String
        public let attachChart: Bool

        public init(text: String, attachChart: Bool) {
            self.text = text
            self.attachChart = attachChart
        }
    }

    public var draft = ""
    public var attachChart = false
    public private(set) var sent: [String] = []
    private var recallIndex: Int?

    public init() {}

    public var isRecalling: Bool { recallIndex != nil }

    public static func analysis() -> Submission {
        Submission(text: AgentPrompt.analysis, attachChart: true)
    }

    public mutating func submit() -> Submission? {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let submission = Submission(text: text, attachChart: attachChart)
        finish(text)
        return submission
    }

    public mutating func recallPrevious() {
        guard !sent.isEmpty else { return }
        guard draft.isEmpty || recallIndex != nil else { return }
        let index = recallIndex.map { max($0 - 1, 0) } ?? sent.count - 1
        recallIndex = index
        draft = sent[index]
    }

    public mutating func recallNext() {
        guard let index = recallIndex else { return }
        if index + 1 < sent.count {
            recallIndex = index + 1
            draft = sent[index + 1]
        } else {
            recallIndex = nil
            draft = ""
        }
    }

    public mutating func restore(_ text: String) {
        draft = draft.isEmpty ? text : text + "\n" + draft
        recallIndex = nil
    }

    public static func insertNewline(into text: String, selection: NSRange) -> (text: String, cursor: Int) {
        let source = text as NSString
        let location = min(max(selection.location, 0), source.length)
        let length = min(max(selection.length, 0), source.length - location)
        let result = source.replacingCharacters(in: NSRange(location: location, length: length), with: "\n")
        return (result, location + 1)
    }

    private mutating func finish(_ text: String) {
        draft = ""
        attachChart = false
        recallIndex = nil
        if sent.last != text { sent.append(text) }
    }
}
