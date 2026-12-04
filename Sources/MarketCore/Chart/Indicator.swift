import Foundation

public enum IndicatorPane: Int, Sendable, Comparable, CaseIterable {
    case price, volume, rsi, macd

    public static func < (lhs: IndicatorPane, rhs: IndicatorPane) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum IndicatorColor: String, Sendable, CaseIterable {
    case blue, purple, orange, teal, indigo, gray
}

public enum IndicatorColumn: String, Sendable, CaseIterable {
    case ema20, ema50, vwap
    case rsi14
    case bbUpper = "bb_upper"
    case bbMid = "bb_mid"
    case bbLower = "bb_lower"
    case macd
    case macdSignal = "macd_signal"
    case macdHist = "macd_hist"

    public var header: String { rawValue }
}

public struct IndicatorSpec: Sendable {
    public let indicator: Indicator
    public let title: String
    public let toolName: String
    public let pane: IndicatorPane
    public let color: IndicatorColor
    public let accent: IndicatorColor?
    public let columns: [IndicatorColumn]
    public let resetsDaily: Bool
}

public enum Indicator: String, Sendable, CaseIterable, Codable, Hashable, Identifiable {
    case ema20, ema50, vwap, rsi, bollinger, macd, volume

    public var id: String { rawValue }
    public var spec: IndicatorSpec { Self.table[self] ?? Self.fallback }

    public static let defaults: Set<Indicator> = [.ema20, .volume]

    public static var specs: [IndicatorSpec] { allCases.map(\.spec) }
    public static var columns: [IndicatorColumn] { specs.flatMap(\.columns) }

    private static func make(
        _ indicator: Indicator, _ title: String, _ toolName: String, _ pane: IndicatorPane,
        _ color: IndicatorColor, accent: IndicatorColor? = nil, resetsDaily: Bool = false, _ columns: [IndicatorColumn] = []
    ) -> (Indicator, IndicatorSpec) {
        (indicator, IndicatorSpec(indicator: indicator, title: title, toolName: toolName, pane: pane, color: color, accent: accent, columns: columns, resetsDaily: resetsDaily))
    }

    private static let table: [Indicator: IndicatorSpec] = Dictionary(uniqueKeysWithValues: [
        make(.ema20, "EMA 20", "ema20", .price, .blue, [.ema20]),
        make(.ema50, "EMA 50", "ema50", .price, .purple, [.ema50]),
        make(.vwap, "VWAP", "vwap", .price, .orange, resetsDaily: true, [.vwap]),
        make(.rsi, "RSI 14", "rsi14", .rsi, .indigo, [.rsi14]),
        make(.bollinger, "Bollinger 20, 2", "bollinger", .price, .teal, [.bbUpper, .bbMid, .bbLower]),
        make(.macd, "MACD 12, 26, 9", "macd", .macd, .blue, accent: .orange, [.macd, .macdSignal, .macdHist]),
        make(.volume, "Volume", "volume", .volume, .gray),
    ])

    private static let fallback = IndicatorSpec(indicator: .volume, title: "Volume", toolName: "volume", pane: .volume, color: .gray, accent: nil, columns: [], resetsDaily: false)
}
