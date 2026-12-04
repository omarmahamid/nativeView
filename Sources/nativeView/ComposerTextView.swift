import AgentClient
import AppKit
import SwiftUI

extension ComposerKey {
    init?(event: NSEvent) {
        guard event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return nil }
        switch event.keyCode {
        case 36, 76: self = .returnKey
        case 53: self = .escape
        case 126: self = .up
        case 125: self = .down
        case 48: self = .tab
        default: return nil
        }
    }
}

final class PromptTextView: NSTextView {
    var onKey: ((ComposerKey, Bool) -> ComposerAction)?
    var placeholder = ""

    override func keyDown(with event: NSEvent) {
        guard !hasMarkedText(), let key = ComposerKey(event: event) else {
            super.keyDown(with: event)
            return
        }
        switch onKey?(key, event.modifierFlags.contains(.shift)) ?? .passThrough {
        case .passThrough: super.keyDown(with: event)
        case .insertNewline: breakLine()
        default: break
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window?.makeFirstResponder(self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, let font else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0), y: textContainerInset.height)
        (placeholder as NSString).draw(at: origin, withAttributes: [.font: font, .foregroundColor: NSColor.placeholderTextColor])
    }

    private func breakLine() {
        let edit = ComposerState.insertNewline(into: string, selection: selectedRange())
        string = edit.text
        setSelectedRange(NSRange(location: edit.cursor, length: 0))
        didChangeText()
    }
}

struct ComposerTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    let focusToken: Int
    let placeholder: String
    let onKey: (ComposerKey, Bool) -> ComposerAction

    static let font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular)

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = PromptTextView()
        textView.font = Self.font
        textView.isRichText = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.textContainerInset = NSSize(width: 0, height: 2)
        textView.textContainer?.lineFragmentPadding = 0
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = context.coordinator
        textView.onKey = { [weak coordinator = context.coordinator] key, shift in
            coordinator?.parent.onKey(key, shift) ?? .passThrough
        }
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = textView
        context.coordinator.textView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let textView = coordinator.textView else { return }
        textView.placeholder = placeholder
        textView.isEditable = context.environment.isEnabled
        if textView.string != text {
            textView.string = text
            textView.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
            textView.needsDisplay = true
            coordinator.measure()
        }
        if coordinator.focusToken != focusToken {
            coordinator.focusToken = focusToken
            DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ComposerTextView
        weak var textView: PromptTextView?
        var focusToken = -1

        init(_ parent: ComposerTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            textView.needsDisplay = true
            measure()
        }

        func measure() {
            guard let textView, let layout = textView.layoutManager, let container = textView.textContainer else { return }
            layout.ensureLayout(for: container)
            let measured = ceil(layout.usedRect(for: container).height + textView.textContainerInset.height * 2)
            if abs(measured - parent.height) > 0.5 {
                DispatchQueue.main.async { self.parent.height = measured }
            }
        }
    }
}
