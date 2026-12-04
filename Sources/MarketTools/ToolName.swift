import Foundation

public enum ToolName: String, CaseIterable, Sendable, Hashable {
    case getWatchlist = "get_watchlist"
    case getQuote = "get_quote"
    case getBars = "get_bars"
    case getIndicators = "get_indicators"
    case getChartState = "get_chart_state"
    case showChart = "show_chart"
    case listAlerts = "list_alerts"
    case createAlert = "create_alert"
    case deleteAlert = "delete_alert"

    public var spec: ToolSpec { ToolRegistry.spec(for: self) }
}
