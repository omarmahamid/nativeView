import Foundation

public struct MarkdownItem: Equatable, Sendable {
    public var text: String
    public var children: [MarkdownList]

    public init(text: String, children: [MarkdownList]) {
        self.text = text
        self.children = children
    }
}

public struct MarkdownList: Equatable, Sendable {
    public let ordered: Bool
    public let start: Int
    public var items: [MarkdownItem]

    public init(ordered: Bool, start: Int, items: [MarkdownItem]) {
        self.ordered = ordered
        self.start = start
        self.items = items
    }
}

public enum MarkdownBlock: Equatable, Sendable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case list(MarkdownList)
    case code(language: String, text: String, isClosed: Bool)
    case quote([MarkdownBlock])
    case rule
}

public enum MarkdownInline {
    public static func attributed(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    static func repaired(_ text: String) -> String {
        var result = text
        if result.filter({ $0 == "`" }).count % 2 == 1 { return result + "`" }
        if result.components(separatedBy: "**").count % 2 == 0 { result += "**" }
        return result
    }
}
