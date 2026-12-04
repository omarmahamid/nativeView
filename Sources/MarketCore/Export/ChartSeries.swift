import Foundation

public struct ChartSeries: Sendable, Equatable {
    public let bars: [Bar]
    public let ema20: [Double?]
    public let ema50: [Double?]
    public let vwap: [Double?]
    public let rsi: [Double?]
    public let bollinger: BollingerBands
    public let macd: MACDSeries

    public static let empty = ChartSeries(bars: [], interval: .m5)

    public init(bars: [Bar], interval: BarInterval) {
        let closes = bars.map(\.close)
        self.bars = bars
        ema20 = Indicators.ema(closes, period: 20)
        ema50 = Indicators.ema(closes, period: 50)
        vwap = Indicators.vwap(bars, sessionSeconds: interval == .d1 ? nil : 86400)
        rsi = Indicators.rsi(closes, period: 14)
        bollinger = Indicators.bollinger(closes, period: 20, deviations: 2)
        macd = Indicators.macd(closes, fast: 12, slow: 26, signal: 9)
    }

    public func values(_ column: IndicatorColumn) -> [Double?] {
        switch column {
        case .ema20: ema20
        case .ema50: ema50
        case .vwap: vwap
        case .rsi14: rsi
        case .bbUpper: bollinger.upper
        case .bbMid: bollinger.middle
        case .bbLower: bollinger.lower
        case .macd: macd.line
        case .macdSignal: macd.signal
        case .macdHist: macd.histogram
        }
    }

    public func value(_ column: IndicatorColumn, at index: Int) -> Double? {
        let values = values(column)
        return values.indices.contains(index) ? values[index] : nil
    }
}
