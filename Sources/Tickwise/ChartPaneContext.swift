import Charts
import MarketCore
import SwiftUI

enum ChartMetrics {
    static let axisWidth: CGFloat = 62
    static let timeAxisHeight: CGFloat = 22
    static let volumeHeight: CGFloat = 70
    static let rsiHeight: CGFloat = 90
    static let macdHeight: CGFloat = 100
    static let paneSpacing: CGFloat = 4
}

struct PaneContext {
    let series: ChartSeries
    let interval: BarInterval
    let range: Range<Int>
    let style: ChartStyle
    let indicators: Set<Indicator>
    let groups: [BarGroup]
    let axis: TimeAxisLayout
    let xDomain: ClosedRange<Double>
    let timeZone: TimeZone
    let chart: ChartModel
    let interactive: Bool
    let ticksByIndex: [Int: TimeTick]

    init(
        series: ChartSeries, interval: BarInterval, viewport: ChartViewport, axis: TimeAxisLayout,
        timeZone: TimeZone, chart: ChartModel, interactive: Bool
    ) {
        self.series = series
        self.interval = interval
        range = viewport.range
        style = viewport.style
        indicators = viewport.indicators
        groups = Decimation.groups(window: viewport.range)
        self.axis = axis
        xDomain = viewport.xDomain
        self.timeZone = timeZone
        self.chart = chart
        self.interactive = interactive
        ticksByIndex = Dictionary(axis.ticks.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func bar(_ group: BarGroup) -> Bar {
        group.range.count == 1 ? series.bars[group.range.lowerBound] : group.aggregate(series.bars)
    }

    func value(_ column: IndicatorColumn, _ group: BarGroup) -> Double? {
        series.value(column, at: group.range.upperBound - 1)
    }

    func color(_ indicator: Indicator) -> Color { Theme.color(indicator.spec.color) }
    func accent(_ indicator: Indicator) -> Color { Theme.color(indicator.spec.accent ?? indicator.spec.color) }
}

extension View {
    func paneTimeAxis(_ context: PaneContext, showsLabels: Bool) -> some View {
        chartXAxis {
            AxisMarks(values: context.axis.ticks.map { Double($0.index) }) { value in
                AxisGridLine().foregroundStyle(Theme.gridSoft)
                if showsLabels, let index = value.as(Double.self), let tick = context.ticksByIndex[Int(index)] {
                    AxisValueLabel(anchor: .top) {
                        Text(tick.label)
                            .font(.caption2.weight(tick.emphasis == .regular ? .regular : .semibold))
                            .foregroundStyle(tick.emphasis == .regular ? .secondary : .primary)
                            .fixedSize()
                    }
                }
            }
        }
    }

    func paneValueAxis(desiredCount: Int? = nil, values: [Double]? = nil, label: @escaping (Double) -> String) -> some View {
        chartYAxis {
            if let values {
                AxisMarks(position: .trailing, values: values) { value in
                    AxisGridLine().foregroundStyle(Theme.gridSoft)
                    AxisValueLabel { PaneAxisLabel(value: value, label: label) }
                }
            } else {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: desiredCount ?? 5)) { value in
                    AxisGridLine().foregroundStyle(Theme.gridSoft)
                    AxisValueLabel { PaneAxisLabel(value: value, label: label) }
                }
            }
        }
    }
}

struct PaneAxisLabel: View {
    let value: AxisValue
    let label: (Double) -> String

    var body: some View {
        if let number = value.as(Double.self) {
            Text(label(number))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: ChartMetrics.axisWidth, alignment: .leading)
        }
    }
}
