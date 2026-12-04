import MarketCore
import SwiftUI

struct ChartPanes: View, Equatable {
    let series: ChartSeries
    let interval: BarInterval
    let viewport: ChartViewport
    let alerts: [AlertRule]
    let timeZone: TimeZone
    let chart: ChartModel
    let interactive: Bool
    let onAddAlert: ((Double) -> Void)?

    nonisolated static func == (lhs: ChartPanes, rhs: ChartPanes) -> Bool {
        lhs.series == rhs.series && lhs.interval == rhs.interval && lhs.viewport.range == rhs.viewport.range
            && lhs.viewport.style == rhs.viewport.style && lhs.viewport.indicators == rhs.viewport.indicators
            && lhs.alerts == rhs.alerts && lhs.timeZone == rhs.timeZone && lhs.interactive == rhs.interactive
    }

    private var lowerPanes: [IndicatorPane] {
        [IndicatorPane.volume, .rsi, .macd].filter { pane in viewport.indicators.contains { $0.spec.pane == pane } }
    }

    var body: some View {
        GeometryReader { geometry in
            let plotWidth = geometry.size.width - ChartMetrics.axisWidth
            let axis = TimeAxis.layout(bars: series.bars, range: viewport.range, interval: interval, timeZone: timeZone, width: plotWidth)
            let context = PaneContext(series: series, interval: interval, viewport: viewport, axis: axis, timeZone: timeZone, chart: chart, interactive: interactive)
            let yDomain = PriceScale.domain(series: series, window: viewport.range, style: viewport.style, indicators: viewport.indicators)
            let panes = lowerPanes
            VStack(spacing: ChartMetrics.paneSpacing) {
                PriceChartView(context: context, yDomain: yDomain, alerts: alerts, showsTimeAxis: panes.isEmpty, onAddAlert: onAddAlert)
                ForEach(panes, id: \.self) { pane in
                    let isLast = pane == panes.last
                    lower(pane, context, showsTimeAxis: isLast)
                        .frame(height: height(pane) + (isLast ? ChartMetrics.timeAxisHeight : 0))
                }
            }
        }
    }

    @ViewBuilder
    private func lower(_ pane: IndicatorPane, _ context: PaneContext, showsTimeAxis: Bool) -> some View {
        switch pane {
        case .volume: VolumeChartView(context: context, showsTimeAxis: showsTimeAxis)
        case .rsi: RSIChartView(context: context, showsTimeAxis: showsTimeAxis)
        case .macd: MACDChartView(context: context, showsTimeAxis: showsTimeAxis)
        case .price: EmptyView()
        }
    }

    private func height(_ pane: IndicatorPane) -> CGFloat {
        switch pane {
        case .volume: ChartMetrics.volumeHeight
        case .rsi: ChartMetrics.rsiHeight
        case .macd: ChartMetrics.macdHeight
        case .price: 0
        }
    }
}
