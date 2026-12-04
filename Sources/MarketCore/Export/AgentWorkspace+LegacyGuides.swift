import Foundation

extension AgentWorkspace {
    public static let phaseOneGuide = """
    # nativeView agent workspace

    This folder belongs to nativeView, a market charting app on this Mac. The app refreshes the files below every time the user sends you a message, so read them again instead of trusting an earlier copy.

    - `market.json` has the time it was written, the symbol and interval the user is looking at, the latest quote for every symbol on the watchlist (price, time, change since the 24h reference as a fraction), the connection status of each data feed, and the path of the chart file.
    - `charts/<VENUE>_<TICKER>_<interval>.csv` holds the chart on screen, one row per bar, oldest first. Only the chart currently on screen is kept here.

    CSV columns: `time_utc` (ISO 8601, UTC), `open`, `high`, `low`, `close`, `volume`, `ema20`, `ema50`, `vwap`, `rsi14`. An empty cell means the indicator has not warmed up yet at that bar. VWAP restarts every UTC day on intraday intervals.

    Data comes from Coinbase (crypto) and Alpaca IEX (US equities). Free feeds can be delayed, partial or wrong. Treat this as material for analysis and discussion, never as something to act on automatically, and nothing here is investment advice.

    Keep any files you create inside this folder.
    """

    public static let phaseTwoGuide = """
    \(phaseOneGuide)

    The `nativeview` MCP tools (get_watchlist, get_quote, get_bars, get_indicators, get_chart_state, show_chart, list_alerts, create_alert, delete_alert) read live data from the running app and are the preferred way to get quotes, bars and indicators for any symbol beyond the chart on screen.
    They need nativeView to be running. show_chart, create_alert and delete_alert change the app, so use them only when the user asks.
    """

    public static let phaseThreeGuide = """
    # nativeView agent workspace

    This folder belongs to nativeView, a market charting app on this Mac. The app refreshes the files below every time the user sends you a message, so read them again instead of trusting an earlier copy.

    - `market.json` has the time it was written, the symbol and interval the user is looking at, the latest quote for every symbol on the watchlist (price, time, change since the 24h reference as a fraction), the connection status of each data feed, and the path of the chart file.
    - `charts/<VENUE>_<TICKER>_<interval>.csv` holds the chart on screen, one row per bar, oldest first. Only the chart currently on screen is kept here.

    CSV columns: `time_utc` (ISO 8601, UTC), `open`, `high`, `low`, `close`, `volume`, `ema20`, `ema50`, `vwap`, `rsi14`, `bb_upper`, `bb_mid`, `bb_lower`, `macd`, `macd_signal`, `macd_hist`. An empty cell means the indicator has not warmed up yet at that bar. VWAP restarts every UTC day on intraday intervals. Bollinger Bands use a 20 bar average and 2 standard deviations. MACD uses 12, 26 and 9 bar exponential averages and `macd_hist` is `macd` minus `macd_signal`. The chart on screen can hold up to 2,000 bars, so the file can be longer than the 300 bars the tools return.

    Data comes from Coinbase (crypto) and Alpaca IEX (US equities). Free feeds can be delayed, partial or wrong. Treat this as material for analysis and discussion, never as something to act on automatically, and nothing here is investment advice.

    Keep any files you create inside this folder.

    The `nativeview` MCP tools (get_watchlist, get_quote, get_bars, get_indicators, get_chart_state, show_chart, list_alerts, create_alert, delete_alert) read live data from the running app and are the preferred way to get quotes, bars and indicators for any symbol beyond the chart on screen.
    They need nativeView to be running. show_chart, create_alert and delete_alert change the app, so use them only when the user asks.
    """

    public static let replaceableGuides = [phaseOneGuide, phaseTwoGuide, phaseThreeGuide]
}
