import AgentClient
import MarketCore
import SwiftUI

struct ChartScene {
    let name: String
    let title: String
    let size: CGSize
    let series: ChartSeries
    let interval: BarInterval
    let viewport: ChartViewport
    let alerts: [AlertRule]
    let timeZone: TimeZone
}

enum SnapshotScenes {
    static let berlin = TimeZone(identifier: "Europe/Berlin") ?? .current
    static let newYork = TimeZone(identifier: "America/New_York") ?? .current
    static let utc = TimeZone(secondsFromGMT: 0) ?? .current
    static let standardSize = CGSize(width: 1180, height: 620)
    static let tallSize = CGSize(width: 1180, height: 860)
    static let defaultIndicators: Set<Indicator> = [.ema20, .volume]

    static func viewport(
        total: Int, count: Int? = nil, style: ChartStyle = .candles, indicators: Set<Indicator> = defaultIndicators,
        offsetFromLatest: Int = 0, hover: ChartHover? = nil
    ) -> ChartViewport {
        var viewport = ChartViewport(style: style, indicators: indicators).resized(total: total)
        if let count { viewport = viewport.zoomed(by: Double(viewport.count) / Double(count), anchor: 1) }
        viewport = viewport.panned(bars: -Double(offsetFromLatest))
        return hover.map { viewport.hovering($0) } ?? viewport
    }

    static func chartScenes() -> [ChartScene] {
        let crypto = SyntheticMarket.bars(times: SyntheticMarket.times(start: "2026-12-01T06:00:00Z", count: 300, step: 900), base: 56_400, volatility: 0.0016, seed: 11)
        let equity = SyntheticMarket.bars(
            times: SyntheticMarket.sessionTimes(opens: ["2026-12-02T14:30:00Z", "2026-12-03T14:30:00Z"], barsPerSession: 78, step: 300),
            base: 346.8, volatility: 0.0009, seed: 23
        )
        let daily = SyntheticMarket.bars(times: SyntheticMarket.weekdayTimes(start: "2026-06-01T00:00:00Z", count: 190), base: 2_950, volatility: 0.011, seed: 37)
        let hourly = SyntheticMarket.bars(times: SyntheticMarket.times(start: "2026-11-20T00:00:00Z", count: 400, step: 3600), base: 3_420, volatility: 0.004, seed: 41)
        let small = SyntheticMarket.bars(times: SyntheticMarket.times(start: "2026-12-03T00:00:00Z", count: 260, step: 300), base: 0.5231, volatility: 0.0022, seed: 53)
        let alertBase = hourly.suffix(160).map { $0 }
        let last = alertBase.last?.close ?? 3_400
        let eth = Symbol(venue: .coinbase, ticker: "ETH-USD")
        let alertRules = [
            AlertRule(symbol: eth, direction: .above, price: last * 1.012),
            AlertRule(symbol: eth, direction: .below, price: last * 0.985, state: .fired(at: SyntheticMarket.date("2026-12-03T08:00:00Z"))),
        ]
        let every: Set<Indicator> = Set(Indicator.allCases)
        return [
            scene("crypto-3day-intraday", "BTC-USD · 15m", crypto, .m15, viewport(total: 300, count: 300), zone: berlin),
            scene("equity-5m-two-sessions", "AAPL · 5m", equity, .m5, viewport(total: 156, count: 156, indicators: [.ema20, .vwap, .volume]), zone: newYork),
            scene("daily-year-boundary", "ETH-USD · 1d", daily, .d1, viewport(total: 190, count: 130, indicators: [.ema20, .ema50, .volume]), zone: newYork),
            scene("all-indicators", "ETH-USD · 1h", hourly, .h1, viewport(total: 400, count: 160, indicators: every), size: tallSize, zone: berlin),
            scene("line-style", "ETH-USD · 1h", hourly, .h1, viewport(total: 400, count: 160, style: .line), zone: berlin),
            scene("hover-crosshair", "ETH-USD · 1h", hourly, .h1, viewport(total: 400, count: 160, indicators: [.ema20, .bollinger, .volume, .rsi], hover: ChartHover(index: 330, pane: .price, yFraction: 0.42)), size: tallSize, zone: berlin),
            scene("zoomed-30-bars", "ETH-USD · 1h", hourly, .h1, viewport(total: 400, count: 30, offsetFromLatest: 12), zone: berlin),
            scene("alerts-on-chart", "ETH-USD · 1h", alertBase, .h1, viewport(total: alertBase.count, count: 120), alerts: alertRules, zone: berlin),
            scene("sub-dollar-price", "XRP-USD · 5m", small, .m5, viewport(total: 260, count: 130), zone: utc),
        ]
    }

    private static func scene(
        _ name: String, _ title: String, _ bars: [Bar], _ interval: BarInterval, _ viewport: ChartViewport,
        size: CGSize = standardSize, alerts: [AlertRule] = [], zone: TimeZone
    ) -> ChartScene {
        ChartScene(name: name, title: title, size: size, series: ChartSeries(bars: bars, interval: interval), interval: interval, viewport: viewport, alerts: alerts, timeZone: zone)
    }
}
