import Charts
import MarketCore
import SwiftUI

struct VolumeChartView: View {
    let series: ChartSeries
    let range: Range<Int>
    let xDomain: ClosedRange<Double>
    @Binding var hover: Int?

    var body: some View {
        Chart {
            ForEach(range, id: \.self) { index in
                let bar = series.bars[index]
                RectangleMark(
                    xStart: .value("Start", Double(index) - 0.34),
                    xEnd: .value("End", Double(index) + 0.34),
                    yStart: .value("Base", 0),
                    yEnd: .value("Volume", bar.volume)
                )
                .foregroundStyle(Theme.tint(for: bar).opacity(0.65))
            }
            if let hover {
                RuleMark(x: .value("Bar", Double(hover)))
                    .foregroundStyle(.secondary.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartXScale(domain: xDomain)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 2)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let volume = value.as(Double.self) {
                        Text(Format.volume(volume)).frame(width: 62, alignment: .leading)
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            Text("Volume").font(.caption2).foregroundStyle(.secondary).padding(4)
        }
        .hoverIndex($hover, in: range)
    }
}

struct RSIChartView: View {
    let series: ChartSeries
    let range: Range<Int>
    let xDomain: ClosedRange<Double>
    @Binding var hover: Int?

    var body: some View {
        Chart {
            RectangleMark(
                xStart: .value("Start", xDomain.lowerBound),
                xEnd: .value("End", xDomain.upperBound),
                yStart: .value("Low band", 30),
                yEnd: .value("High band", 70)
            )
            .foregroundStyle(.secondary.opacity(0.08))
            ForEach(range, id: \.self) { index in
                if let value = series.rsi[index] {
                    LineMark(x: .value("Bar", Double(index)), y: .value("RSI", value))
                        .foregroundStyle(Theme.rsi)
                        .lineStyle(StrokeStyle(lineWidth: 1.4))
                }
            }
            if let hover {
                RuleMark(x: .value("Bar", Double(hover)))
                    .foregroundStyle(.secondary.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...100)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [30, 50, 70]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let level = value.as(Int.self) {
                        Text("\(level)").frame(width: 62, alignment: .leading)
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            Text(rsiLabel).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).padding(4)
        }
        .hoverIndex($hover, in: range)
    }

    private var rsiLabel: String {
        let index = min(max(hover ?? (series.bars.count - 1), 0), series.bars.count - 1)
        guard let value = series.rsi[index] else { return "RSI 14" }
        return "RSI 14  " + value.formatted(.number.precision(.fractionLength(1)))
    }
}
