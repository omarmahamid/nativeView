import Charts
import MarketCore
import SwiftUI

struct PriceChartView: View {
    let context: PaneContext
    let yDomain: ClosedRange<Double>
    let alerts: [AlertRule]
    let showsTimeAxis: Bool
    let onAddAlert: ((Double) -> Void)?

    private var overlays: [Indicator] {
        Indicator.allCases.filter { context.indicators.contains($0) && $0.spec.pane == .price && $0 != .bollinger }
    }

    private func seriesKey(_ indicator: Indicator, _ group: BarGroup) -> String {
        guard indicator.spec.resetsDaily, context.interval != .d1 else { return indicator.rawValue }
        let session = Int(context.series.bars[group.range.lowerBound].time.timeIntervalSince1970 / 86400)
        return "\(indicator.rawValue)-\(session)"
    }

    var body: some View {
        let ticks = PriceScale.ticks(yDomain)
        let minimumBody = (yDomain.upperBound - yDomain.lowerBound) * 0.003
        Chart {
            ForEach(context.axis.separators, id: \.self) { index in
                RuleMark(x: .value("Day", Double(index) - 0.5))
                    .foregroundStyle(Theme.gridSoft)
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            if context.indicators.contains(.bollinger) { bollinger }
            if context.style == .candles {
                candles(minimumBody)
            } else {
                ForEach(context.groups, id: \.range.lowerBound) { group in
                    LineMark(x: .value("Bar", group.x), y: .value("Close", context.bar(group).close), series: .value("Series", "close"))
                        .foregroundStyle(Theme.line)
                        .lineStyle(StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                }
            }
            ForEach(overlays) { indicator in
                if let column = indicator.spec.columns.first {
                    ForEach(context.groups, id: \.range.lowerBound) { group in
                        if let value = context.value(column, group) {
                            LineMark(x: .value("Bar", group.x), y: .value(indicator.spec.title, value), series: .value("Indicator", seriesKey(indicator, group)))
                                .foregroundStyle(context.color(indicator))
                                .lineStyle(StrokeStyle(lineWidth: 1.4, lineJoin: .round))
                        }
                    }
                }
            }
        }
        .chartXScale(domain: context.xDomain)
        .chartYScale(domain: yDomain)
        .paneTimeAxis(context, showsLabels: showsTimeAxis)
        .paneValueAxis(values: ticks.values) { PriceFormat.axisText($0, step: ticks.step) }
        .chartLegend(.hidden)
        .overlay(alignment: .topLeading) {
            LegendLayer(chart: context.chart, series: context.series, indicators: context.indicators, pane: .price)
        }
        .chartOverlay { proxy in
            PaneOverlay(
                proxy: proxy,
                context: context,
                pane: .price,
                yDomain: yDomain,
                alerts: alerts,
                showsTimeTag: showsTimeAxis,
                onAddAlert: onAddAlert
            )
        }
    }

    @ChartContentBuilder
    private func candles(_ minimumBody: Double) -> some ChartContent {
        ForEach(context.groups, id: \.range.lowerBound) { group in
            let bar = context.bar(group)
            let tint = Theme.tint(for: bar)
            RuleMark(x: .value("Bar", group.x), yStart: .value("Low", bar.low), yEnd: .value("High", bar.high))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .foregroundStyle(tint)
            RectangleMark(
                xStart: .value("Body start", group.x - 0.34 * group.width),
                xEnd: .value("Body end", group.x + 0.34 * group.width),
                yStart: .value("Body low", min(bar.open, bar.close) - minimumBody / 2),
                yEnd: .value("Body high", max(bar.open, bar.close) + minimumBody / 2)
            )
            .foregroundStyle(tint)
        }
    }

    @ChartContentBuilder
    private var bollinger: some ChartContent {
        let color = context.color(.bollinger)
        ForEach(context.groups, id: \.range.lowerBound) { group in
            if let upper = context.value(.bbUpper, group), let lower = context.value(.bbLower, group), let middle = context.value(.bbMid, group) {
                AreaMark(x: .value("Bar", group.x), yStart: .value("Lower", lower), yEnd: .value("Upper", upper), series: .value("Band", "area"))
                    .foregroundStyle(color.opacity(0.13))
                LineMark(x: .value("Bar", group.x), y: .value("Upper", upper), series: .value("Band", "upper"))
                    .foregroundStyle(color.opacity(0.75))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                LineMark(x: .value("Bar", group.x), y: .value("Lower", lower), series: .value("Band", "lower"))
                    .foregroundStyle(color.opacity(0.75))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                LineMark(x: .value("Bar", group.x), y: .value("Middle", middle), series: .value("Band", "middle"))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
    }
}
