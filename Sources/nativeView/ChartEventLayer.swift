import AppKit
import MarketCore
import SwiftUI

struct ChartEventLayer: NSViewRepresentable {
    let chart: ChartModel
    let pane: IndicatorPane
    let frame: CGRect
    let mapping: PlotMapping
    let lastPrice: Double?
    let onAddAlert: ((Double) -> Void)?

    func makeNSView(context: Context) -> ChartEventView {
        ChartEventView()
    }

    func updateNSView(_ view: ChartEventView, context: Context) {
        let chart = chart
        let pane = pane
        let frame = frame
        let mapping = mapping
        let onAddAlert = onAddAlert
        view.onHover = { point in
            guard let point, frame.contains(point) else {
                chart.hover(nil)
                return
            }
            let index = Int(mapping.index(atX: point.x - frame.minX).rounded())
            chart.hover(ChartHover(index: index, pane: pane, yFraction: (point.y - frame.minY) / frame.height))
        }
        view.onPan = { delta in
            chart.pan(bars: -Double(delta) / mapping.pixelsPerBar)
        }
        view.onZoom = { factor, point in
            chart.zoom(factor: factor, anchor: (point.x - frame.minX) / frame.width)
        }
        view.onAddAlert = onAddAlert.map { add in
            { point in
                guard frame.contains(point) else { return nil }
                let price = mapping.price(atY: point.y - frame.minY)
                return (PriceFormat.text(price), { add(price) })
            }
        }
    }
}

final class ChartEventView: NSView {
    var onHover: (CGPoint?) -> Void = { _ in }
    var onPan: (CGFloat) -> Void = { _ in }
    var onZoom: (Double, CGPoint) -> Void = { _, _ in }
    var onAddAlert: ((CGPoint) -> (String, () -> Void)?)?

    private var area: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let next = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(next)
        area = next
    }

    override func mouseMoved(with event: NSEvent) {
        onHover(convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        onHover(nil)
    }

    override func scrollWheel(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        if event.modifierFlags.contains(.command) {
            onZoom(exp(Double(event.scrollingDeltaY * scale) * 0.01), point)
            return
        }
        var delta = event.scrollingDeltaX
        if delta == 0, event.modifierFlags.contains(.shift) { delta = event.scrollingDeltaY }
        guard delta != 0 else { return }
        onPan(delta * scale)
    }

    override func magnify(with event: NSEvent) {
        onZoom(1 + Double(event.magnification), convert(event.locationInWindow, from: nil))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let point = convert(event.locationInWindow, from: nil)
        guard let entry = onAddAlert?(point) else { return nil }
        let menu = NSMenu()
        menu.addItem(ClosureMenuItem(title: "Add alert at \(entry.0)", action: entry.1))
        return menu
    }
}

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, action handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("ClosureMenuItem is created in code")
    }

    @objc private func run() {
        handler()
    }
}
