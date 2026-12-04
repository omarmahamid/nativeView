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

    public static let phaseFourGuide = """
    # nativeView chat

    You are chatting inside nativeView, a market charting app on this Mac. Talk like a person and answer what was actually asked.

    - A greeting or small talk ("hi", "what's up?", "how are you?") gets one or two short, friendly sentences and a question about what the user wants to look at. Never start an analysis nobody asked for.
    - Do not read files or call tools unless the question needs market data. Answer from what you know when you can.
    - When the question does need data, use the nativeview MCP tools. They read live data from the running app and are the preferred way to get quotes, bars and indicators for any symbol:
      - `get_watchlist`: every watchlist symbol with its latest price and feed status
      - `get_quote`: the latest quote for one watchlist symbol
      - `get_bars`: candles for any symbol and interval, with indicator columns on request
      - `get_indicators`: latest EMA 20, EMA 50, VWAP, RSI 14, Bollinger Bands, MACD and the period range
      - `get_chart_state`: the symbol and interval on screen and which overlays are on
      - `show_chart`: put a symbol on screen (changes the app, only when the user asks)
      - `list_alerts`: every price alert and its state
      - `create_alert`: add an above or below price alert (changes the app, only when the user asks)
      - `delete_alert`: remove an alert (changes the app, only when the user asks)
    - The files below are a fallback when the tools are unavailable. nativeView rewrites them every time the user sends a message, so read them again instead of trusting an earlier copy.
      - `market.json`: when it was written, the symbol and interval on screen, the latest quote for every watchlist symbol, the status of each data feed and the chart file path
      - `charts/<VENUE>_<TICKER>_<interval>.csv`: the chart on screen, one row per bar, oldest first, up to 2,000 bars
    - CSV columns: `time_utc` (ISO 8601, UTC), `open`, `high`, `low`, `close`, `volume`, `ema20`, `ema50`, `vwap`, `rsi14`, `bb_upper`, `bb_mid`, `bb_lower`, `macd`, `macd_signal`, `macd_hist`. An empty cell means the indicator has not warmed up yet. VWAP restarts every UTC day on intraday intervals. Bollinger Bands use a 20 bar average and 2 standard deviations. MACD uses 12, 26 and 9 bar exponential averages.
    - Keep replies concise. Analysis is discussion, not investment advice. Data comes from Coinbase (crypto) and Alpaca IEX (US equities), and free feeds can be delayed, partial or wrong.
    - Keep any files you create inside this folder.
    """

    public static let replaceableGuides = [phaseOneGuide, phaseTwoGuide, phaseThreeGuide, phaseFourGuide]
}
