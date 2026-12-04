import AgentClient
import SwiftUI

struct ToolCallRow: View {
    let call: ToolCallItem
    @State private var expanded: Bool
    @State private var showAll: Bool

    init(call: ToolCallItem, expanded: Bool = false, showAll: Bool = false) {
        self.call = call
        _expanded = State(initialValue: expanded)
        _showAll = State(initialValue: showAll)
    }

    private var hasDetail: Bool {
        !call.inputFields.isEmpty || !call.output.isEmpty
    }

    var body: some View {
        let summary = call.summary
        VStack(alignment: .leading, spacing: 4) {
            Button { if hasDetail { expanded.toggle() } } label: {
                HStack(spacing: 6) {
                    StatusGlyph(status: call.status)
                    Text(summary.word).fontWeight(.semibold)
                    Text(summary.detail).lineLimit(1).truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded { ToolDetail(call: call, showAll: $showAll) }
        }
    }
}

struct ToolDetail: View {
    let call: ToolCallItem
    @Binding var showAll: Bool

    private static let cappedLines = 10

    var body: some View {
        let lines = call.output.split(separator: "\n", omittingEmptySubsequences: false)
        let capped = !showAll && lines.count > Self.cappedLines
        VStack(alignment: .leading, spacing: 5) {
            ForEach(call.inputFields, id: \.label) { field in
                if field.isCode {
                    CodeBlock(text: field.value)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(field.label):").foregroundStyle(.tertiary)
                        Text(field.value).textSelection(.enabled).lineLimit(4)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }
            if !lines.isEmpty && !call.output.isEmpty {
                CodeBlock(text: capped ? lines.prefix(Self.cappedLines).joined(separator: "\n") : call.output, scrolls: true)
                if lines.count > Self.cappedLines {
                    Button(showAll ? "Show less" : "Show all \(lines.count) lines") { showAll.toggle() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .padding(.leading, 19)
    }
}

struct CodeBlock: View {
    let text: String
    var scrolls = false

    var body: some View {
        let label = Text(text.isEmpty ? " " : text)
            .font(.system(size: 11, design: .monospaced))
            .textSelection(.enabled)
            .padding(6)
        Group {
            if scrolls {
                ViewThatFits(in: .horizontal) {
                    label.fixedSize(horizontal: true, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView(.horizontal) { label.fixedSize(horizontal: true, vertical: true) }
                }
            } else {
                label.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
    }
}

private struct StaticGlyphsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var staticGlyphs: Bool {
        get { self[StaticGlyphsKey.self] }
        set { self[StaticGlyphsKey.self] = newValue }
    }
}

struct Spinner: View {
    @Environment(\.staticGlyphs) private var staticGlyphs

    var body: some View {
        if staticGlyphs {
            Image(systemName: "circle.dotted").foregroundStyle(.secondary)
        } else {
            ProgressView().controlSize(.mini).scaleEffect(0.6)
        }
    }
}

struct StatusGlyph: View {
    let status: ToolCallStatus

    var body: some View {
        Group {
            switch status {
            case .pending, .inProgress:
                Spinner()
            case .completed:
                Image(systemName: "checkmark").foregroundStyle(Theme.up)
            case .failed:
                Image(systemName: "xmark").foregroundStyle(Theme.down)
            case .unknown:
                Image(systemName: "circle.fill").font(.system(size: 4)).foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 9, weight: .bold))
        .frame(width: 12, height: 12)
    }
}
