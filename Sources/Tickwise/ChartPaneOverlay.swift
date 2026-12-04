import Charts
import MarketCore
import SwiftUI

struct PaneOverlay: View {
    let proxy: ChartProxy
    let context: PaneContext
    let pane: IndicatorPane
    let yDomain: ClosedRange<Double>
    let alerts: [AlertRule]
    let showsTimeTag: Bool
    let onAddAlert: ((Double) -> Void)?

    var body: some View {
        GeometryReader { geometry in
            if let anchor = proxy.plotFrame {
                let frame = geometry[anchor]
                let mapping = PlotMapping(xDomain: context.xDomain, yDomain: yDomain, width: frame.width, height: frame.height)
                ZStack(alignment: .topLeading) {
                    if pane == .price {
                        PriceMarkers(context: context, frame: frame, mapping: mapping, alerts: alerts)
                    }
                    CrosshairLayer(
                        chart: context.chart,
                        series: context.series,
                        interval: context.interval,
                        timeZone: context.timeZone,
                        pane: pane,
                        frame: frame,
                        mapping: mapping,
                        showsTimeTag: showsTimeTag,
                        chartWidth: geometry.size.width
                    )
                    if context.interactive {
                        ChartEventLayer(
                            chart: context.chart,
                            pane: pane,
                            frame: frame,
                            mapping: mapping,
                            lastPrice: context.series.bars.last?.close,
                            onAddAlert: pane == .price ? onAddAlert : nil
                        )
                    }
                }
            }
        }
    }
}

struct PriceTag: View {
    let text: String
    var symbol: String?
    var fill: Color = Theme.tagFill
    var foreground: Color = Theme.tagText

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.system(size: 7, weight: .bold)) }
            Text(text).font(.caption2.monospacedDigit().weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .frame(width: ChartMetrics.axisWidth - 6, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 3))
    }
}

struct PriceMarkers: View {
    let context: PaneContext
    let frame: CGRect
    let mapping: PlotMapping
    let alerts: [AlertRule]

    private var lastIndex: Int { context.series.bars.count - 1 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(alerts) { rule in
                if let y = visibleY(rule.price) {
                    let armed = rule.state == .armed
                    dashed(y: y, color: armed ? Theme.alert : .secondary.opacity(0.5), opacity: armed ? 0.9 : 0.5)
                    axisTag(y: y) {
                        PriceTag(
                            text: PriceFormat.text(rule.price),
                            symbol: armed ? "bell.fill" : "bell.slash.fill",
                            fill: armed ? Theme.alert : Color.secondary.opacity(0.35),
                            foreground: armed ? Color.black.opacity(0.85) : .secondary
                        )
                    }
                }
            }
            if let last = context.series.bars.last {
                let tint = Theme.tint(up: BarChange.isUp(context.series.bars, at: lastIndex))
                let inside = mapping.y(of: last.close) >= 0 && mapping.y(of: last.close) <= frame.height
                if inside { dashed(y: mapping.y(of: last.close), color: tint, opacity: 0.8) }
                axisTag(y: min(max(mapping.y(of: last.close), 8), frame.height - 8)) {
                    PriceTag(text: PriceFormat.text(last.close), fill: tint, foreground: .white)
                }
            }
            extremes
        }
        .allowsHitTesting(false)
    }

    private func visibleY(_ price: Double) -> Double? {
        let y = mapping.y(of: price)
        return y >= 0 && y <= frame.height ? y : nil
    }

    private func dashed(y: Double, color: Color, opacity: Double) -> some View {
        Path { path in
            path.move(to: CGPoint(x: frame.minX, y: frame.minY + y))
            path.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + y))
        }
        .stroke(color.opacity(opacity), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
    }

    private func axisTag(y: Double, @ViewBuilder content: () -> some View) -> some View {
        content().position(x: frame.maxX + 3 + (ChartMetrics.axisWidth - 6) / 2, y: frame.minY + y)
    }

    @ViewBuilder
    private var extremes: some View {
        if let found = PriceScale.extremes(series: context.series, window: context.range, style: context.style) {
            marker(price: found.highPrice, index: found.highIndex, isHigh: true)
            marker(price: found.lowPrice, index: found.lowIndex, isHigh: false)
        }
    }

    private func marker(price: Double, index: Int, isHigh: Bool) -> some View {
        let rawX = mapping.x(of: Double(index))
        let y = mapping.y(of: price)
        let crowded = isHigh && rawX < 300 && y < 72
        let x = crowded ? rawX + 62 : min(max(rawX, 40), frame.width - 40)
        return HStack(spacing: 3) {
            Image(systemName: isHigh ? "arrowtriangle.down.fill" : "arrowtriangle.up.fill").font(.system(size: 6))
            Text(PriceFormat.text(price)).font(.caption2.monospacedDigit())
        }
        .foregroundStyle(.secondary)
        .fixedSize()
        .position(x: frame.minX + x, y: frame.minY + y + (crowded ? 4 : isHigh ? -11 : 11))
    }
}
