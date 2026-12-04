import Foundation

public enum ChartExport {
    public static let barHeader = "time_utc,open,high,low,close,volume"
    public static let header = "\(barHeader),ema20,ema50,vwap,rsi14"
    public static let recentBarCount = 30

    public static func csv(_ series: ChartSeries, last limit: Int? = nil, indicators: Bool = true) -> String {
        let start = limit.map { max(series.bars.count - $0, 0) } ?? 0
        let rows = (start..<series.bars.count).map { row(series, at: $0, indicators: indicators) }
        return ([indicators ? header : barHeader] + rows).joined(separator: "\n") + "\n"
    }

    public static func timestamp(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle())
    }

    public static func fileName(symbol: Symbol, interval: BarInterval) -> String {
        "\(sanitized(symbol.venue.rawValue))_\(sanitized(symbol.ticker))_\(interval.rawValue).csv"
    }

    public static func summary(symbol: Symbol, interval: BarInterval, series: ChartSeries, quote: Quote?, csvPath: String?) -> String {
        guard let first = series.bars.first, let last = series.bars.last, let end = series.bars.indices.last else {
            return "Chart: \(symbol.id), interval \(interval.rawValue). No bars are loaded."
        }
        var lines = [
            "Chart: \(symbol.id), interval \(interval.rawValue)",
            "Bars: \(series.bars.count) from \(timestamp(first.time)) to \(timestamp(last.time))",
            "Last close: \(ExportNumber.text(last.close))",
            "EMA20: \(cell(series.ema20, end))",
            "EMA50: \(cell(series.ema50, end))",
            "VWAP: \(cell(series.vwap, end))",
            "RSI14: \(cell(series.rsi, end))",
            "24h change: \(quote?.changeFraction.map { String(format: "%+.2f%%", $0 * 100) } ?? "unavailable")",
        ]
        if let csvPath { lines.append("Full data: \(csvPath)") }
        lines.append("Last \(min(recentBarCount, series.bars.count)) bars:")
        return lines.joined(separator: "\n") + "\n" + csv(series, last: recentBarCount)
    }

    private static func row(_ series: ChartSeries, at index: Int, indicators: Bool) -> String {
        let bar = series.bars[index]
        let cells = [bar.open, bar.high, bar.low, bar.close, bar.volume].map(ExportNumber.text)
        let extra = indicators ? [series.ema20, series.ema50, series.vwap, series.rsi].map { cell($0, index) } : []
        return ([timestamp(bar.time)] + cells + extra).joined(separator: ",")
    }

    private static func cell(_ values: [Double?], _ index: Int) -> String {
        guard values.indices.contains(index), let value = values[index] else { return "" }
        return ExportNumber.text(value)
    }

    private static func sanitized(_ text: String) -> String {
        String(text.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "." ? $0 : "_" })
    }
}

public enum ExportNumber {
    public static func text(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        var text = String(format: "%.10f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text == "-0" ? "0" : text
    }
}
