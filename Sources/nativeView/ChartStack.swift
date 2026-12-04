import Charts
import MarketCore
import SwiftUI

struct ChartStack: View {
    let series: ChartSeries
    let interval: BarInterval
    let enabled: Set<ChartIndicator>
    let visibleCount: Int
    @State private var hover: Int?

    private var range: Range<Int> {
        let count = min(visibleCount, series.bars.count)
        return (series.bars.count - count)..<series.bars.count
    }

    private var xDomain: ClosedRange<Double> {
        (Double(range.lowerBound) - 0.8)...(Double(range.upperBound) + 2.5)
    }

    private var inspected: Int {
        min(max(hover ?? (series.bars.count - 1), 0), series.bars.count - 1)
    }

    var body: some View {
        VStack(spacing: 6) {
            ReadoutBar(bar: series.bars[inspected], interval: interval, isHovering: hover != nil)
            PriceChartView(series: series, interval: interval, enabled: enabled, range: range, xDomain: xDomain, hover: $hover)
            if enabled.contains(.volume) {
                VolumeChartView(series: series, range: range, xDomain: xDomain, hover: $hover)
                    .frame(height: 70)
            }
            if enabled.contains(.rsi) {
                RSIChartView(series: series, range: range, xDomain: xDomain, hover: $hover)
                    .frame(height: 100)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }
}

struct ReadoutBar: View {
    let bar: Bar
    let interval: BarInterval
    let isHovering: Bool

    var body: some View {
        HStack(spacing: 14) {
            Text(Format.barTime(bar.time, interval: interval))
                .foregroundStyle(isHovering ? .primary : .secondary)
            field("O", bar.open)
            field("H", bar.high)
            field("L", bar.low)
            field("C", bar.close)
            Text("Vol \(Format.volume(bar.volume))").foregroundStyle(.secondary)
            Spacer()
        }
        .font(.caption.monospacedDigit())
        .frame(height: 18)
    }

    private func field(_ name: String, _ value: Double) -> some View {
        HStack(spacing: 3) {
            Text(name).foregroundStyle(.secondary)
            Text(Format.price(value)).foregroundStyle(Theme.tint(for: bar))
        }
    }
}

struct HoverReader: ViewModifier {
    @Binding var hover: Int?
    let range: Range<Int>

    func body(content: Content) -> some View {
        content.chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            guard let frame = proxy.plotFrame else { return }
                            let x = location.x - geometry[frame].origin.x
                            guard let value: Double = proxy.value(atX: x) else { return }
                            hover = min(max(Int(value.rounded()), range.lowerBound), range.upperBound - 1)
                        case .ended:
                            hover = nil
                        }
                    }
            }
        }
    }
}

extension View {
    func hoverIndex(_ hover: Binding<Int?>, in range: Range<Int>) -> some View {
        modifier(HoverReader(hover: hover, range: range))
    }

    func sharedPriceAxis() -> some View {
        chartYAxis {
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let price = value.as(Double.self) {
                        Text(Format.price(price)).frame(width: 62, alignment: .leading)
                    }
                }
            }
        }
    }
}
