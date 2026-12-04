import Charts
import MarketCore
import SwiftUI

struct PriceChartView: View {
    let series: ChartSeries
    let interval: BarInterval
    let enabled: Set<ChartIndicator>
    let range: Range<Int>
    let xDomain: ClosedRange<Double>
    @Binding var hover: Int?

    private var yDomain: ClosedRange<Double> {
        let slice = series.bars[range]
        var low = slice.map(\.low).min() ?? 0
        var high = slice.map(\.high).max() ?? 1
        for (indicator, values) in overlays where enabled.contains(indicator) {
            for value in values[range].compactMap({ $0 }) {
                low = min(low, value)
                high = max(high, value)
            }
        }
        let pad = max((high - low) * 0.06, high * 1e-6)
        return (low - pad)...(high + pad)
    }

    private var overlays: [(ChartIndicator, [Double?])] {
        [(.ema20, series.ema20), (.ema50, series.ema50), (.vwap, series.vwap)]
    }

    private var tickIndices: [Double] {
        let step = max(range.count / 6, 1)
        return stride(from: range.lowerBound + step, to: range.upperBound, by: step).map(Double.init)
    }

    var body: some View {
        let domain = yDomain
        let minimumBody = (domain.upperBound - domain.lowerBound) * 0.003
        Chart {
            ForEach(range, id: \.self) { index in
                let bar = series.bars[index]
                let tint = Theme.tint(for: bar)
                RuleMark(
                    x: .value("Bar", Double(index)),
                    yStart: .value("Low", bar.low),
                    yEnd: .value("High", bar.high)
                )
                .lineStyle(StrokeStyle(lineWidth: 1))
                .foregroundStyle(tint)
                RectangleMark(
                    xStart: .value("Body start", Double(index) - 0.34),
                    xEnd: .value("Body end", Double(index) + 0.34),
                    yStart: .value("Body low", min(bar.open, bar.close) - minimumBody / 2),
                    yEnd: .value("Body high", max(bar.open, bar.close) + minimumBody / 2)
                )
                .foregroundStyle(tint)
            }
            ForEach(overlays, id: \.0) { indicator, values in
                if enabled.contains(indicator) {
                    ForEach(range, id: \.self) { index in
                        if let value = values[index] {
                            LineMark(
                                x: .value("Bar", Double(index)),
                                y: .value(indicator.rawValue, value),
                                series: .value("Indicator", indicator.rawValue)
                            )
                            .foregroundStyle(color(indicator))
                            .lineStyle(StrokeStyle(lineWidth: 1.4))
                            .interpolationMethod(.monotone)
                        }
                    }
                }
            }
            if let hover {
                RuleMark(x: .value("Bar", Double(hover)))
                    .foregroundStyle(.secondary.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: tickIndices) { value in
                AxisGridLine()
                if let index = value.as(Double.self), series.bars.indices.contains(Int(index)) {
                    AxisValueLabel(anchor: .top) {
                        Text(Format.axisTime(series.bars[Int(index)].time, interval: interval)).font(.caption2)
                    }
                }
            }
        }
        .sharedPriceAxis()
        .overlay(alignment: .topLeading) { legend }
        .hoverIndex($hover, in: range)
    }

    private var legend: some View {
        HStack(spacing: 10) {
            ForEach(overlays, id: \.0) { indicator, _ in
                if enabled.contains(indicator) {
                    HStack(spacing: 4) {
                        Circle().fill(color(indicator)).frame(width: 7, height: 7)
                        Text(indicator.rawValue).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(6)
    }

    private func color(_ indicator: ChartIndicator) -> Color {
        switch indicator {
        case .ema20: Theme.ema20
        case .ema50: Theme.ema50
        case .vwap: Theme.vwap
        case .volume, .rsi: .secondary
        }
    }
}
