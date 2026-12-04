import Charts
import MarketCore
import SwiftUI

struct PaneChrome: ViewModifier {
    let context: PaneContext
    let pane: IndicatorPane
    let indicator: Indicator
    let yDomain: ClosedRange<Double>
    let showsTimeAxis: Bool

    func body(content: Content) -> some View {
        content
            .chartXScale(domain: context.xDomain)
            .paneTimeAxis(context, showsLabels: showsTimeAxis)
            .chartLegend(.hidden)
            .overlay(alignment: .topLeading) {
                LegendLayer(chart: context.chart, series: context.series, indicators: [indicator], pane: pane)
            }
            .chartOverlay { proxy in
                PaneOverlay(proxy: proxy, context: context, pane: pane, yDomain: yDomain, alerts: [], showsTimeTag: showsTimeAxis, onAddAlert: nil)
            }
    }
}

struct VolumeChartView: View {
    let context: PaneContext
    let showsTimeAxis: Bool

    private var yDomain: ClosedRange<Double> {
        0...max(context.groups.map { context.bar($0).volume }.max() ?? 1, 1e-9) * 1.1
    }

    var body: some View {
        Chart {
            ForEach(context.groups, id: \.range.lowerBound) { group in
                let bar = context.bar(group)
                RectangleMark(
                    xStart: .value("Start", group.x - 0.34 * group.width),
                    xEnd: .value("End", group.x + 0.34 * group.width),
                    yStart: .value("Base", 0),
                    yEnd: .value("Volume", bar.volume)
                )
                .foregroundStyle(Theme.tint(for: bar).opacity(0.65))
            }
        }
        .chartYScale(domain: yDomain)
        .paneValueAxis(desiredCount: 2) { Format.volume($0) }
        .modifier(PaneChrome(context: context, pane: .volume, indicator: .volume, yDomain: yDomain, showsTimeAxis: showsTimeAxis))
    }
}

struct RSIChartView: View {
    let context: PaneContext
    let showsTimeAxis: Bool

    var body: some View {
        Chart {
            RectangleMark(
                xStart: .value("Start", context.xDomain.lowerBound),
                xEnd: .value("End", context.xDomain.upperBound),
                yStart: .value("Low band", 30),
                yEnd: .value("High band", 70)
            )
            .foregroundStyle(.secondary.opacity(0.08))
            ForEach(context.groups, id: \.range.lowerBound) { group in
                if let value = context.value(.rsi14, group) {
                    LineMark(x: .value("Bar", group.x), y: .value("RSI", value))
                        .foregroundStyle(context.color(.rsi))
                        .lineStyle(StrokeStyle(lineWidth: 1.4))
                }
            }
        }
        .chartYScale(domain: 0...100)
        .paneValueAxis(values: [30, 50, 70]) { String(Int($0)) }
        .modifier(PaneChrome(context: context, pane: .rsi, indicator: .rsi, yDomain: 0...100, showsTimeAxis: showsTimeAxis))
    }
}

struct MACDChartView: View {
    let context: PaneContext
    let showsTimeAxis: Bool

    private var yDomain: ClosedRange<Double> {
        PriceScale.paneDomain(series: context.series, window: context.range, columns: Indicator.macd.spec.columns, includingZero: true)
    }

    var body: some View {
        Chart {
            RuleMark(y: .value("Zero", 0))
                .foregroundStyle(Color.secondary.opacity(0.45))
                .lineStyle(StrokeStyle(lineWidth: 1))
            ForEach(context.groups, id: \.range.lowerBound) { group in
                if let histogram = context.value(.macdHist, group) {
                    RectangleMark(
                        xStart: .value("Start", group.x - 0.34 * group.width),
                        xEnd: .value("End", group.x + 0.34 * group.width),
                        yStart: .value("Base", 0),
                        yEnd: .value("Histogram", histogram)
                    )
                    .foregroundStyle(Theme.tint(forChange: histogram).opacity(0.6))
                }
            }
            ForEach(context.groups, id: \.range.lowerBound) { group in
                if let line = context.value(.macd, group) {
                    LineMark(x: .value("Bar", group.x), y: .value("MACD", line), series: .value("Line", "macd"))
                        .foregroundStyle(context.color(.macd))
                        .lineStyle(StrokeStyle(lineWidth: 1.4))
                }
                if let signal = context.value(.macdSignal, group) {
                    LineMark(x: .value("Bar", group.x), y: .value("Signal", signal), series: .value("Line", "signal"))
                        .foregroundStyle(context.accent(.macd))
                        .lineStyle(StrokeStyle(lineWidth: 1.4))
                }
            }
        }
        .chartYScale(domain: yDomain)
        .paneValueAxis(desiredCount: 3, label: PriceFormat.text)
        .modifier(PaneChrome(context: context, pane: .macd, indicator: .macd, yDomain: yDomain, showsTimeAxis: showsTimeAxis))
    }
}
