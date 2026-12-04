import MarketCore
import SwiftUI

struct ChartStack: View {
    let chart: ChartModel
    let alerts: [AlertRule]
    let timeZone: TimeZone
    let interactive: Bool
    let onAddAlert: ((Double) -> Void)?

    var body: some View {
        let series = chart.series
        let viewport = chart.viewport
        VStack(spacing: 6) {
            ReadoutBar(
                series: series,
                interval: chart.interval,
                index: viewport.hover?.index ?? (series.bars.count - 1),
                isHovering: viewport.hover != nil,
                isLoadingOlder: chart.isLoadingOlder,
                timeZone: timeZone
            )
            ChartPanes(
                series: series,
                interval: chart.interval,
                viewport: viewport,
                alerts: alerts,
                timeZone: timeZone,
                chart: chart,
                interactive: interactive,
                onAddAlert: onAddAlert
            )
            .equatable()
        }
        .overlay(alignment: .topTrailing) {
            if !viewport.isFollowingLatest {
                Button { chart.followLatest() } label: { Label("Latest", systemImage: "forward.end.fill") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .padding(.top, 30)
                    .padding(.trailing, ChartMetrics.axisWidth + 10)
                    .help("Jump to the newest bar")
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
    }
}

struct ReadoutBar: View {
    let series: ChartSeries
    let interval: BarInterval
    let index: Int
    let isHovering: Bool
    let isLoadingOlder: Bool
    let timeZone: TimeZone

    var body: some View {
        HStack(spacing: 14) {
            if series.bars.indices.contains(index) {
                let bar = series.bars[index]
                let tint = Theme.tint(up: BarChange.isUp(series.bars, at: index))
                Text(ChartClock.label(bar.time, interval: interval, timeZone: timeZone))
                    .foregroundStyle(isHovering ? .primary : .secondary)
                field("O", bar.open, tint)
                field("H", bar.high, tint)
                field("L", bar.low, tint)
                field("C", bar.close, tint)
                Text(BarChange.fraction(series.bars, at: index).map(Format.percent) ?? "–").foregroundStyle(tint)
                Text("Vol \(Format.volume(bar.volume))").foregroundStyle(.secondary)
            }
            Spacer()
            if isLoadingOlder {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    Text("Loading history").foregroundStyle(.secondary)
                }
            }
        }
        .font(.caption.monospacedDigit())
        .frame(height: 18)
    }

    private func field(_ name: String, _ value: Double, _ tint: Color) -> some View {
        HStack(spacing: 3) {
            Text(name).foregroundStyle(.secondary)
            Text(Format.price(value)).foregroundStyle(tint)
        }
    }
}
