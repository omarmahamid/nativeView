import Foundation

public struct LegendEntry: Identifiable, Equatable, Sendable {
    public let indicator: Indicator
    public let values: [String]

    public var id: String { indicator.rawValue }
    public var text: String { ([indicator.spec.title] + values).joined(separator: "  ") }
}

public enum IndicatorLegend {
    public static func entries(series: ChartSeries, indicators: Set<Indicator>, pane: IndicatorPane, at index: Int) -> [LegendEntry] {
        Indicator.allCases.filter { indicators.contains($0) && $0.spec.pane == pane }.map { entry($0, series, index) }
    }

    public static func entry(_ indicator: Indicator, _ series: ChartSeries, _ index: Int) -> LegendEntry {
        let values = indicator.spec.columns.map { column in
            series.value(column, at: index).map { text($0, column) } ?? "–"
        }
        return LegendEntry(indicator: indicator, values: values)
    }

    private static func text(_ value: Double, _ column: IndicatorColumn) -> String {
        column == .rsi14 ? String(format: "%.1f", value) : PriceFormat.text(value)
    }
}

public enum BarChange {
    public static func fraction(_ bars: [Bar], at index: Int) -> Double? {
        guard bars.indices.contains(index) else { return nil }
        let reference = index > 0 ? bars[index - 1].close : bars[index].open
        guard reference != 0 else { return nil }
        return (bars[index].close - reference) / reference
    }

    public static func isUp(_ bars: [Bar], at index: Int) -> Bool {
        guard bars.indices.contains(index) else { return true }
        let reference = index > 0 ? bars[index - 1].close : bars[index].open
        return bars[index].close >= reference
    }
}
