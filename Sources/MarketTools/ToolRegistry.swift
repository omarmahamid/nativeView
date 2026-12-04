import Foundation
import MarketCore

public enum ToolRegistry {
    public static let all: [ToolSpec] = ToolName.allCases.map(spec)

    private static let symbolSummary = "Market symbol as VENUE:TICKER, for example COINBASE:BTC-USD (crypto) or US:AAPL (US equity)."
    private static let intervalSummary = "Candle interval: 1m, 5m, 15m, 1h or 1d."

    private static let symbol = ToolParameter(name: .symbol, kind: .text(allowed: nil), summary: symbolSummary, required: true)
    private static let interval = ToolParameter(name: .interval, kind: .text(allowed: BarInterval.allCases.map(\.rawValue)), summary: intervalSummary, required: true)

    public static func spec(for tool: ToolName) -> ToolSpec {
        switch tool {
        case .getWatchlist:
            ToolSpec(name: tool, description: "List every symbol on the nativeView watchlist with its latest price, quote time, change fraction since the 24h reference, and the connection status of each data feed.", readOnly: true, parameters: [])
        case .getQuote:
            ToolSpec(name: tool, description: "Latest quote for one watchlist symbol. Says so when the symbol is not on the watchlist instead of inventing a price.", readOnly: true, parameters: [symbol])
        case .getBars:
            ToolSpec(name: tool, description: "OHLCV candles for any symbol, oldest first, as CSV with a header. Works for symbols that are not on the watchlist. Optionally adds the indicator columns: ema20, ema50, vwap, rsi14, bb_upper, bb_mid, bb_lower, macd, macd_signal and macd_hist.", readOnly: true, parameters: [
                symbol,
                interval,
                ToolParameter(name: .limit, kind: .integer(range: ToolLimits.bars, defaultValue: ToolLimits.defaultBars), summary: "Number of most recent bars to return.", required: false),
                ToolParameter(name: .includeIndicators, kind: .flag(defaultValue: false), summary: "Add the indicator columns (ema20, ema50, vwap, rsi14, bb_upper, bb_mid, bb_lower, macd, macd_signal, macd_hist). An empty cell means the indicator has not warmed up.", required: false),
            ])
        case .getIndicators:
            ToolSpec(name: tool, description: "Latest EMA20, EMA50, VWAP, RSI14, Bollinger Bands (bb_upper, bb_mid, bb_lower) and MACD (macd, macd_signal, macd_hist), plus last close, period high and low and percent change over the most recent 300 bars of the interval.", readOnly: true, parameters: [symbol, interval])
        case .getChartState:
            ToolSpec(name: tool, description: "The symbol and interval currently on screen in nativeView and which chart overlays are enabled.", readOnly: true, parameters: [])
        case .showChart:
            ToolSpec(name: tool, description: "Put a symbol on screen in nativeView, adding it to the watchlist if it is absent, and optionally switch the interval. Changes what the user sees.", readOnly: false, parameters: [
                symbol,
                ToolParameter(name: .interval, kind: .text(allowed: BarInterval.allCases.map(\.rawValue)), summary: intervalSummary, required: false),
            ])
        case .listAlerts:
            ToolSpec(name: tool, description: "List every price alert rule with its id, symbol, direction, price and state (armed or fired).", readOnly: true, parameters: [])
        case .createAlert:
            ToolSpec(name: tool, description: "Create a price alert on a watchlist symbol. It fires once when the price crosses the level while nativeView is running. Changes the user's alerts.", readOnly: false, parameters: [
                symbol,
                ToolParameter(name: .direction, kind: .text(allowed: AlertDirection.allCases.map(\.rawValue)), summary: "above fires when price rises to the level, below when it falls to it.", required: true),
                ToolParameter(name: .price, kind: .number(above: 0), summary: "Price level, greater than zero.", required: true),
            ])
        case .deleteAlert:
            ToolSpec(name: tool, description: "Delete one price alert by id, as listed by list_alerts. Changes the user's alerts.", readOnly: false, parameters: [
                ToolParameter(name: .id, kind: .text(allowed: nil), summary: "Alert id from list_alerts.", required: true),
            ])
        }
    }
}
