import MarketCore
import SwiftUI

struct CrosshairLayer: View {
    let chart: ChartModel
    let series: ChartSeries
    let interval: BarInterval
    let timeZone: TimeZone
    let pane: IndicatorPane
    let frame: CGRect
    let mapping: PlotMapping
    let showsTimeTag: Bool
    let chartWidth: CGFloat

    var body: some View {
        if let hover = chart.viewport.hover, series.bars.indices.contains(hover.index) {
            let x = frame.minX + mapping.x(of: Double(hover.index))
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: x, y: frame.minY))
                    path.addLine(to: CGPoint(x: x, y: frame.maxY))
                    if hover.pane == pane {
                        let y = frame.minY + hover.yFraction * frame.height
                        path.move(to: CGPoint(x: frame.minX, y: y))
                        path.addLine(to: CGPoint(x: frame.maxX, y: y))
                    }
                }
                .stroke(Color.secondary.opacity(0.75), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                if pane == .price, hover.pane == .price {
                    PriceTag(text: PriceFormat.text(mapping.price(atFraction: hover.yFraction)))
                        .position(x: frame.maxX + 3 + (ChartMetrics.axisWidth - 6) / 2, y: frame.minY + hover.yFraction * frame.height)
                }
                if showsTimeTag {
                    let text = ChartClock.label(series.bars[hover.index].time, interval: interval, timeZone: timeZone)
                    Text(text)
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(Theme.tagText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.tagFill, in: RoundedRectangle(cornerRadius: 3))
                        .fixedSize()
                        .position(x: min(max(x, 48), chartWidth - 48), y: frame.maxY + 12)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

struct LegendLayer: View {
    let chart: ChartModel
    let series: ChartSeries
    let indicators: Set<Indicator>
    let pane: IndicatorPane

    var body: some View {
        let index = min(max(chart.viewport.hover?.index ?? (series.bars.count - 1), 0), max(series.bars.count - 1, 0))
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Indicator.allCases.filter { indicators.contains($0) && $0.spec.pane == pane }) { indicator in
                HStack(spacing: 5) {
                    Capsule().fill(Theme.color(indicator.spec.color)).frame(width: 10, height: 3)
                    Text(text(indicator, index))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 3))
            }
        }
        .padding(6)
        .allowsHitTesting(false)
    }

    private func text(_ indicator: Indicator, _ index: Int) -> String {
        guard indicator == .volume else { return IndicatorLegend.entry(indicator, series, index).text }
        guard series.bars.indices.contains(index) else { return indicator.spec.title }
        return "\(indicator.spec.title)  \(Format.volume(series.bars[index].volume))"
    }
}
