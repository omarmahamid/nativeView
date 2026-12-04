import Foundation
import MarketCore

enum ToolFormat {
    static func watchlist(_ report: WatchlistReport) -> String {
        var lines = ["watchlist: \(report.entries.count) symbols"]
        lines += Venue.allCases.map { "feed \($0.rawValue): \((report.feeds[$0] ?? .idle).exportText)" }
        lines.append("symbol,price,quote_time_utc,change_fraction")
        lines += report.entries.map { entry in
            [
                entry.symbol.id,
                entry.quote.map { ExportNumber.text($0.price) } ?? "",
                entry.quote.map { ChartExport.timestamp($0.time) } ?? "",
                entry.quote?.changeFraction.map(ExportNumber.text) ?? "",
            ].joined(separator: ",")
        }
        return lines.joined(separator: "\n")
    }

    static func quote(_ entry: WatchEntry) -> String {
        guard let quote = entry.quote else {
            return [
                "symbol: \(entry.symbol.id)",
                "price: unavailable (no quote received yet)",
                "feed_status: \(entry.status.exportText)",
            ].joined(separator: "\n")
        }
        return [
            "symbol: \(entry.symbol.id)",
            "price: \(ExportNumber.text(quote.price))",
            "quote_time_utc: \(ChartExport.timestamp(quote.time))",
            "change_fraction: \(quote.changeFraction.map(ExportNumber.text) ?? "unavailable")",
            "feed_status: \(entry.status.exportText)",
        ].joined(separator: "\n")
    }

    static func notOnWatchlist(_ symbol: Symbol) -> String {
        "\(symbol.id) is not on the watchlist, so there is no live quote. Use get_bars for its candles, or show_chart to add it to the watchlist."
    }

    static func bars(symbol: Symbol, interval: BarInterval, series: ChartSeries, last count: Int, indicators: Bool) -> String {
        let shown = min(count, series.bars.count)
        return "symbol: \(symbol.id) interval: \(interval.rawValue) bars: \(shown) order: oldest first\n"
            + ChartExport.csv(series, last: count, indicators: indicators)
    }

    static func indicators(symbol: Symbol, interval: BarInterval, series: ChartSeries) -> String? {
        guard let first = series.bars.first, let last = series.bars.last, let end = series.bars.indices.last else { return nil }
        let change = first.close == 0 ? "unavailable" : ExportNumber.text((last.close - first.close) / first.close * 100)
        return [
            "symbol: \(symbol.id)",
            "interval: \(interval.rawValue)",
            "bars_loaded: \(series.bars.count)",
            "range_utc: \(ChartExport.timestamp(first.time)) to \(ChartExport.timestamp(last.time))",
            "last_close: \(ExportNumber.text(last.close))",
            "ema20: \(value(series.ema20, end))",
            "ema50: \(value(series.ema50, end))",
            "vwap: \(value(series.vwap, end))",
            "rsi14: \(value(series.rsi, end))",
            "period_high: \(ExportNumber.text(series.bars.map(\.high).max() ?? last.high))",
            "period_low: \(ExportNumber.text(series.bars.map(\.low).min() ?? last.low))",
            "period_change_percent: \(change)",
        ].joined(separator: "\n")
    }

    static func chartState(_ state: ChartState) -> String {
        let overlays = state.overlays.map { "\($0.name)=\($0.enabled ? "on" : "off")" }.joined(separator: " ")
        return [
            "symbol: \(state.symbol?.id ?? "none")",
            "interval: \(state.interval.rawValue)",
            "overlays: \(overlays)",
        ].joined(separator: "\n")
    }

    static func chartShown(_ shown: ChartShown) -> String {
        let symbol = shown.state.symbol?.id ?? "none"
        let added = shown.addedToWatchlist ? " Added \(symbol) to the watchlist." : ""
        return "Now showing \(symbol) at \(shown.state.interval.rawValue).\(added)\n" + chartState(shown.state)
    }

    static func alerts(_ rules: [AlertRule]) -> String {
        guard !rules.isEmpty else { return "No alerts." }
        return (["id,symbol,direction,price,state"] + rules.map { rule in
            [rule.id.uuidString, rule.symbol.id, rule.direction.rawValue, ExportNumber.text(rule.price), state(rule.state)].joined(separator: ",")
        }).joined(separator: "\n")
    }

    static func created(_ rule: AlertRule) -> String {
        "Created alert \(rule.id.uuidString): \(rule.symbol.id) \(rule.direction.rawValue) \(ExportNumber.text(rule.price)). It is armed and fires once while nativeView is running."
    }

    static func deleted(_ rule: AlertRule) -> String {
        "Deleted alert \(rule.id.uuidString): \(rule.symbol.id) \(rule.direction.rawValue) \(ExportNumber.text(rule.price))."
    }

    private static func state(_ state: AlertState) -> String {
        switch state {
        case .armed: "armed"
        case .fired(let time): "fired:\(ChartExport.timestamp(time))"
        }
    }

    private static func value(_ values: [Double?], _ index: Int) -> String {
        guard values.indices.contains(index), let value = values[index] else { return "unavailable" }
        return ExportNumber.text(value)
    }
}
