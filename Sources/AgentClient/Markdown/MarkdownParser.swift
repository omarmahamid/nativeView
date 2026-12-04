import Foundation

public enum MarkdownParser {
    private struct Entry {
        let indent: Int
        let ordered: Bool
        let number: Int
        var text: String
    }

    private struct State {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var entries: [Entry] = []
        var quote: [String] = []
        var code: (marker: Character, language: String, lines: [String])?
        var sawBlankAfterItem = false

        mutating func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(.paragraph(paragraph.joined(separator: "\n")))
            paragraph = []
        }

        mutating func flushList() {
            guard !entries.isEmpty else { return }
            var position = 0
            while position < entries.count {
                if let list = MarkdownParser.list(entries, &position) { blocks.append(.list(list)) }
            }
            entries = []
            sawBlankAfterItem = false
        }

        mutating func flushQuote() {
            guard !quote.isEmpty else { return }
            blocks.append(.quote(MarkdownParser.parse(quote.joined(separator: "\n"))))
            quote = []
        }

        mutating func flushAll() {
            flushParagraph()
            flushList()
            flushQuote()
        }
    }

    public static func parse(_ text: String, streaming: Bool = false) -> [MarkdownBlock] {
        var state = State()
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for raw in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            consume(String(raw), into: &state)
        }
        if let code = state.code {
            state.blocks.append(.code(language: code.language, text: code.lines.joined(separator: "\n"), isClosed: false))
            state.code = nil
        }
        state.flushAll()
        let blocks = state.blocks.compactMap(pruned)
        return streaming ? repairedTail(blocks) : blocks
    }

    private static func consume(_ raw: String, into state: inout State) {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if let open = state.code {
            if let marker = fence(trimmed), marker.character == open.marker, marker.rest.isEmpty {
                state.blocks.append(.code(language: open.language, text: open.lines.joined(separator: "\n"), isClosed: true))
                state.code = nil
            } else {
                state.code?.lines.append(raw)
            }
            return
        }
        if trimmed.isEmpty {
            state.flushParagraph()
            state.flushQuote()
            if !state.entries.isEmpty { state.sawBlankAfterItem = true }
            return
        }
        if trimmed.hasPrefix(">") {
            state.flushParagraph()
            state.flushList()
            let inner = trimmed.dropFirst()
            state.quote.append(inner.hasPrefix(" ") ? String(inner.dropFirst()) : String(inner))
            return
        }
        state.flushQuote()
        if let marker = fence(trimmed) {
            state.flushAll()
            state.code = (marker.character, marker.rest.split(separator: " ").first.map(String.init) ?? "", [])
        } else if let level = headingLevel(trimmed) {
            state.flushAll()
            state.blocks.append(.heading(level: level, text: String(trimmed.dropFirst(level)).trimmingCharacters(in: .whitespaces)))
        } else if isRule(trimmed) {
            state.flushAll()
            state.blocks.append(.rule)
        } else if let entry = entry(raw) {
            state.flushParagraph()
            state.entries.append(entry)
            state.sawBlankAfterItem = false
        } else if !state.entries.isEmpty, indentWidth(raw) >= 2 || !state.sawBlankAfterItem {
            state.entries[state.entries.count - 1].text += "\n" + trimmed
        } else {
            state.flushList()
            state.paragraph.append(trimmed)
        }
    }

    private static func fence(_ trimmed: String) -> (character: Character, rest: String)? {
        guard let first = trimmed.first, first == "`" || first == "~" else { return nil }
        let run = trimmed.prefix { $0 == first }
        guard run.count >= 3 else { return nil }
        return (first, String(trimmed.dropFirst(run.count)).trimmingCharacters(in: .whitespaces))
    }

    private static func headingLevel(_ trimmed: String) -> Int? {
        let hashes = trimmed.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes) else { return nil }
        let rest = trimmed.dropFirst(hashes)
        return rest.isEmpty || rest.hasPrefix(" ") ? hashes : nil
    }

    private static func isRule(_ trimmed: String) -> Bool {
        let compact = trimmed.filter { $0 != " " }
        guard compact.count >= 3, let first = compact.first, "-*_".contains(first) else { return false }
        return compact.allSatisfy { $0 == first }
    }

    private static func indentWidth(_ raw: String) -> Int {
        raw.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
    }

    private static func entry(_ raw: String) -> Entry? {
        let indent = indentWidth(raw)
        let body = raw.trimmingCharacters(in: .whitespaces)
        if let first = body.first, "-*+".contains(first) {
            let rest = body.dropFirst()
            guard rest.isEmpty || rest.hasPrefix(" ") else { return nil }
            return Entry(indent: indent, ordered: false, number: 1, text: rest.trimmingCharacters(in: .whitespaces))
        }
        let digits = body.prefix { $0.isASCII && $0.isNumber }
        guard (1...9).contains(digits.count), let number = Int(digits) else { return nil }
        let rest = body.dropFirst(digits.count)
        guard let delimiter = rest.first, delimiter == "." || delimiter == ")" else { return nil }
        let text = rest.dropFirst()
        guard text.isEmpty || text.hasPrefix(" ") else { return nil }
        return Entry(indent: indent, ordered: true, number: number, text: text.trimmingCharacters(in: .whitespaces))
    }

    private static func list(_ entries: [Entry], _ position: inout Int) -> MarkdownList? {
        guard position < entries.count else { return nil }
        let base = entries[position].indent
        let ordered = entries[position].ordered
        let start = entries[position].number
        var items: [MarkdownItem] = []
        while position < entries.count, entries[position].indent >= base, entries[position].ordered == ordered {
            var item = MarkdownItem(text: entries[position].text, children: [])
            position += 1
            while position < entries.count, entries[position].indent > base, let child = list(entries, &position) {
                item.children.append(child)
            }
            items.append(item)
        }
        return MarkdownList(ordered: ordered, start: start, items: items)
    }

    private static func pruned(_ block: MarkdownBlock) -> MarkdownBlock? {
        switch block {
        case .heading(_, let text) where text.isEmpty: return nil
        case .list(var list):
            list.items = list.items.compactMap(prunedItem)
            return list.items.isEmpty ? nil : .list(list)
        case .quote(let inner):
            let kept = inner.compactMap(pruned)
            return kept.isEmpty ? nil : .quote(kept)
        default: return block
        }
    }

    private static func prunedItem(_ item: MarkdownItem) -> MarkdownItem? {
        var item = item
        item.children = item.children.compactMap { pruned(.list($0)) }.compactMap { block in
            if case .list(let list) = block { list } else { nil }
        }
        return item.text.isEmpty && item.children.isEmpty ? nil : item
    }

    private static func repairedTail(_ blocks: [MarkdownBlock]) -> [MarkdownBlock] {
        guard let last = blocks.last else { return blocks }
        var result = Array(blocks.dropLast())
        switch last {
        case .paragraph(let text): result.append(.paragraph(MarkdownInline.repaired(text)))
        case .heading(let level, let text): result.append(.heading(level: level, text: MarkdownInline.repaired(text)))
        case .list(var list):
            list.items = repairedItems(list.items)
            result.append(.list(list))
        case .quote(let inner): result.append(.quote(repairedTail(inner)))
        default: result.append(last)
        }
        return result
    }

    private static func repairedItems(_ items: [MarkdownItem]) -> [MarkdownItem] {
        guard var last = items.last else { return items }
        if var child = last.children.last {
            child.items = repairedItems(child.items)
            last.children[last.children.count - 1] = child
        } else {
            last.text = MarkdownInline.repaired(last.text)
        }
        return Array(items.dropLast()) + [last]
    }
}
