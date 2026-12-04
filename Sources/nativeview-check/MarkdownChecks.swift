import AgentClient
import Foundation

enum MarkdownChecks {
    static let sample = """
    ## Trend

    The move is **steady** and *calm* with `ema20` support, see [docs](https://example.com).

    - **The drop:** sold off hard
      - nested one
      - nested two
    - second item
    continues on a lazy line

    1. first
    2. second
       - inner bullet
    3. third

    > quoted *text*
    > more

    ---

    ```swift
    let x = 1
      let y = 2
    ```

    ### Next
    done
    """

    static func item(_ text: String, _ children: [MarkdownList] = []) -> MarkdownItem {
        MarkdownItem(text: text, children: children)
    }

    static let all: [Check] = [
        Check(name: "Markdown parses headings and paragraphs") {
            try expectEqual(MarkdownParser.parse("# One\n## Two\n### Three\n#### Four\ntext\nmore text\n\nnext"), [
                .heading(level: 1, text: "One"), .heading(level: 2, text: "Two"), .heading(level: 3, text: "Three"), .heading(level: 4, text: "Four"),
                .paragraph("text\nmore text"), .paragraph("next"),
            ])
            try expectEqual(MarkdownParser.parse("#hashtag is not a heading"), [.paragraph("#hashtag is not a heading")])
            try expectEqual(MarkdownParser.parse("####### seven"), [.paragraph("####### seven")])
        },
        Check(name: "Markdown parses bullet and numbered lists with one level of nesting") {
            let blocks = MarkdownParser.parse("- a\n  - b\n  - c\n- d\n\n3. x\n4. y\n   - z")
            try expectEqual(blocks, [
                .list(MarkdownList(ordered: false, start: 1, items: [
                    item("a", [MarkdownList(ordered: false, start: 1, items: [item("b"), item("c")])]),
                    item("d"),
                ])),
                .list(MarkdownList(ordered: true, start: 3, items: [
                    item("x"),
                    item("y", [MarkdownList(ordered: false, start: 1, items: [item("z")])]),
                ])),
            ])
            try expectEqual(MarkdownParser.parse("* star\n+ plus\n1) paren"), [
                .list(MarkdownList(ordered: false, start: 1, items: [item("star"), item("plus")])),
                .list(MarkdownList(ordered: true, start: 1, items: [item("paren")])),
            ])
        },
        Check(name: "Markdown list items keep continuation lines and a blank line does not end the list") {
            let blocks = MarkdownParser.parse("- one\ncontinues\n\n- two\n\nplain paragraph")
            try expectEqual(blocks, [
                .list(MarkdownList(ordered: false, start: 1, items: [item("one\ncontinues"), item("two")])),
                .paragraph("plain paragraph"),
            ])
        },
        Check(name: "Markdown parses fenced code verbatim, with language and tildes") {
            let blocks = MarkdownParser.parse("before\n```python\nif x:\n    # not a heading\n    - not a list\n```\nafter\n~~~\nraw\n~~~")
            try expectEqual(blocks, [
                .paragraph("before"),
                .code(language: "python", text: "if x:\n    # not a heading\n    - not a list", isClosed: true),
                .paragraph("after"),
                .code(language: "", text: "raw", isClosed: true),
            ])
            try expectEqual(MarkdownParser.parse("```\n```"), [.code(language: "", text: "", isClosed: true)])
        },
        Check(name: "Markdown parses block quotes with nested blocks and horizontal rules") {
            try expectEqual(MarkdownParser.parse("> # Title\n> - a\n> text\n\nafter"), [
                .quote([.heading(level: 1, text: "Title"), .list(MarkdownList(ordered: false, start: 1, items: [item("a\ntext")]))]),
                .paragraph("after"),
            ])
            try expectEqual(MarkdownParser.parse("a\n\n---\n***\n_ _ _\nb"), [.paragraph("a"), .rule, .rule, .rule, .paragraph("b")])
            try expectEqual(MarkdownParser.parse("**bold** line"), [.paragraph("**bold** line")])
        },
        Check(name: "Markdown handles a full message with every construct in order") {
            let blocks = MarkdownParser.parse(sample)
            try expectEqual(blocks.count, 9)
            try expectEqual(blocks[0], .heading(level: 2, text: "Trend"))
            guard case .paragraph(let text) = blocks[1] else { throw CheckFailure(description: "paragraph") }
            try expect(text.contains("**steady**") && text.contains("[docs]"), text)
            guard case .list(let bullets) = blocks[2] else { throw CheckFailure(description: "bullets") }
            try expectEqual(bullets.items.map(\.text), ["**The drop:** sold off hard", "second item\ncontinues on a lazy line"])
            try expectEqual(bullets.items[0].children.first?.items.map(\.text), ["nested one", "nested two"])
            guard case .list(let numbers) = blocks[3] else { throw CheckFailure(description: "numbers") }
            try expectEqual(numbers.items.map(\.text), ["first", "second", "third"])
            try expectEqual(numbers.items[1].children.first?.items.map(\.text), ["inner bullet"])
            try expectEqual(blocks[4], .quote([.paragraph("quoted *text*\nmore")]))
            try expectEqual(blocks[5], .rule)
            try expectEqual(blocks[6], .code(language: "swift", text: "let x = 1\n  let y = 2", isClosed: true))
            try expectEqual(blocks[7], .heading(level: 3, text: "Next"))
            try expectEqual(blocks[8], .paragraph("done"))
        },
        Check(name: "Markdown copes with a message cut off mid fence, mid list item and mid emphasis") {
            try expectEqual(MarkdownParser.parse("text\n```swift\nlet x = 1\nlet y"), [
                .paragraph("text"), .code(language: "swift", text: "let x = 1\nlet y", isClosed: false),
            ])
            try expectEqual(MarkdownParser.parse("```"), [.code(language: "", text: "", isClosed: false)])
            try expectEqual(MarkdownParser.parse("- first\n- **The dr", streaming: true), [
                .list(MarkdownList(ordered: false, start: 1, items: [item("first"), item("**The dr**")])),
            ])
            try expectEqual(MarkdownParser.parse("- first\n- **The dr").flatMap { block -> [String] in
                if case .list(let list) = block { list.items.map(\.text) } else { [] }
            }, ["first", "**The dr"])
            try expectEqual(MarkdownParser.parse("a `code", streaming: true), [.paragraph("a `code`")])
            try expectEqual(MarkdownParser.parse("## Tr", streaming: true), [.heading(level: 2, text: "Tr")])
            try expectEqual(MarkdownParser.parse("complete **bold** text", streaming: true), [.paragraph("complete **bold** text")])
            for marker in ["-", "- ", "1.", "1. ", "#", "## ", ">", "> "] {
                let blocks = MarkdownParser.parse("text\n\n" + marker, streaming: true)
                try expectEqual(blocks, [.paragraph("text")])
            }
        },
        Check(name: "Markdown never fails on any prefix of a long message or on odd input") {
            let long = sample + "\n- tail **bold"
            var seen = 0
            for end in long.indices {
                let blocks = MarkdownParser.parse(String(long[..<end]), streaming: true)
                seen += blocks.count
            }
            try expect(seen > 0, "parsed prefixes")
            for odd in ["", "\n\n\n", "\t- tabbed\n\t\t- deeper", "   ", "```\n```\n```", ">>> deep", "- - -", "1.2.3", "\r\n- crlf\r\n- item\r\n", "- a\n    - b\n  - c\n      - d"] {
                _ = MarkdownParser.parse(odd, streaming: true)
                _ = MarkdownParser.parse(odd)
            }
            try expectEqual(MarkdownParser.parse(""), [])
            try expectEqual(MarkdownParser.parse("- a\r\n- b"), [.list(MarkdownList(ordered: false, start: 1, items: [item("a"), item("b")]))])
        },
        Check(name: "Markdown inline spans become bold, italic, code and links") {
            let text = MarkdownInline.attributed("a **b** *c* `d` [e](https://example.com/x)")
            try expectEqual(String(text.characters), "a b c d e")
            let runs = Array(text.runs)
            try expect(runs.contains { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }, "bold run")
            try expect(runs.contains { $0.inlinePresentationIntent?.contains(.emphasized) == true }, "italic run")
            try expect(runs.contains { $0.inlinePresentationIntent?.contains(.code) == true }, "code run")
            try expectEqual(runs.compactMap(\.link).map(\.absoluteString), ["https://example.com/x"])
            try expectEqual(String(MarkdownInline.attributed("**broken").characters).isEmpty, false)
        },
    ]
}
