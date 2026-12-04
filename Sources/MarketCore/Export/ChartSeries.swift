import Foundation

public struct ChartSeries: Sendable {
    public let bars: [Bar]
    public let ema20: [Double?]
    public let ema50: [Double?]
    public let vwap: [Double?]
    public let rsi: [Double?]

    public static let empty = ChartSeries(bars: [], interval: .m5)

    public init(bars: [Bar], interval: BarInterval) {
        let closes = bars.map(\.close)
        self.bars = bars
        ema20 = Indicators.ema(closes, period: 20)
        ema50 = Indicators.ema(closes, period: 50)
        vwap = Indicators.vwap(bars, sessionSeconds: interval == .d1 ? nil : 86400)
        rsi = Indicators.rsi(closes, period: 14)
    }
}
