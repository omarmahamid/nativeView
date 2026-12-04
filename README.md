# nativeView

A native macOS market-charting app in SwiftUI that replaces the TradingView desktop app for personal use. Every price provider is normalized into one `Quote` and one `Bar` type inside `MarketCore` before the UI sees it, so providers can be swapped without touching a view.

- Watchlist with live prices and percent change, per-venue feed status, add and remove symbols.
- Candlestick chart (Swift Charts) with EMA 20, EMA 50, VWAP, volume, RSI 14, intervals 1m to 1d, hover crosshair.
- Price alerts (above or below) with in-app banner and system notification.
- Venues: Coinbase Exchange (crypto, keyless) and Alpaca IEX (US equities, needs a free key).

No third-party dependencies. Requires macOS 14+ and Swift 6 (Command Line Tools are enough, Xcode is not needed).

## Build, run, bundle, check

```sh
swift build                          # debug build
swift run nativeView                 # run the app from the shell
Scripts/bundle.sh                    # release build to build/nativeView.app, ad-hoc signed
open build/nativeView.app
swift run nativeview-check           # offline, deterministic checks (exit 0 on success)
swift run nativeview-check --live    # live Coinbase checks, needs network
```

There is no test target because XCTest is absent and Swift Testing runs nothing with Command Line Tools only. `nativeview-check` is the test suite.

## Claude panel

The sparkles button next to the bell opens a panel that talks to Claude over the Agent Client Protocol (ACP, version 1). Press Start Claude and nativeView runs the ACP adapter (`npx -y @agentclientprotocol/claude-agent-acp` by default) through your login shell (`/bin/zsh -lic`), so it finds node the way your terminal does and reuses your existing Claude Code login. If you are signed out, run `claude /login` in Terminal and press Retry. The first start can take a minute while npx downloads the adapter.

What Claude can see is the folder `~/Library/Application Support/nativeView/agent-workspace/`, which is also the session's working directory. Every time you send a message nativeView rewrites it:

- `charts/<VENUE>_<TICKER>_<interval>.csv`: the chart on screen, one row per bar, with EMA 20, EMA 50, VWAP and RSI 14 (empty cells while an indicator warms up).
- `market.json`: the selected symbol and interval, the latest quote for every watchlist symbol, the feed status per venue and the CSV path.
- `CLAUDE.md`: a short guide to the two files. It is written once and never overwritten, so you can edit it.

With "Include chart" on, the message also carries a compact summary and the last 30 bars. Change the command in Settings, Agent (stored in UserDefaults, Reset restores the default).

## MCP tools

```
Claude  <-- MCP over stdio -->  nativeview-mcp (thin, stateless)  <-- JSON lines, Unix socket -->  nativeView app
```

The app owns the feeds, the Alpaca key, the bar cache, the quotes, the alerts and the chart. `nativeview-mcp` holds no data, no credentials and no network access: it turns each MCP tool call into one request on the app's socket (`tools.sock`, or `$NATIVEVIEW_SOCKET`) and relays the answer. nativeView must be running, otherwise every tool returns "nativeView is not running. Open the app and try again."

- `get_watchlist`: every watchlist symbol with latest price, quote time, change fraction and feed status per venue.
- `get_quote(symbol)`: latest quote for one watchlist symbol, or a plain statement that it is not on the watchlist.
- `get_bars(symbol, interval, limit, include_indicators)`: CSV candles, oldest first, for any symbol. Interval is 1m, 5m, 15m, 1h or 1d, limit is 1 to 300 (default 120). Served by the app's own feed and written to the bar cache.
- `get_indicators(symbol, interval)`: latest EMA 20, EMA 50, VWAP, RSI 14, last close, period high and low, percent change over the last 300 bars.
- `get_chart_state`: the symbol and interval on screen and which overlays are on.
- `show_chart(symbol, interval?)`: put a symbol on screen, adding it to the watchlist if absent, and optionally switch the interval. Changes the app.
- `list_alerts`: every alert rule with its state.
- `create_alert(symbol, direction, price)`: above or below, symbol must be on the watchlist. Changes the app.
- `delete_alert(id)`: remove one alert. Changes the app.

Symbols are `VENUE:TICKER`, for example `COINBASE:BTC-USD` or `US:AAPL`. US symbols need the Alpaca key in the app, and the tools say so when it is missing.

The Claude panel gets the server automatically: every session starts with one stdio MCP entry that points at the `nativeview-mcp` binary next to the app executable (`Scripts/bundle.sh` copies it into `Contents/MacOS/`). If the binary is missing the panel shows a notice and the session still starts. For terminal Claude Code, run this once (Settings, Agent shows the exact path with a copy button):

```sh
claude mcp add nativeview -- "/path/to/nativeView.app/Contents/MacOS/nativeview-mcp"
```

`swift run nativeview-check` also runs the real `nativeview-mcp` binary against a synthetic host, so it rebuilds that binary first.

## Where data is stored

`~/Library/Application Support/nativeView/`

- `bars.sqlite`: cached candles, keyed by symbol, interval and time.
- `watchlist.json`: the watchlist.
- `alerts.json`: alert rules.
- `agent-workspace/`: files Claude reads, rewritten on every message.
- `tools.sock`: the Unix socket the MCP server talks to while the app runs (mode 0600, removed on quit).

The Alpaca key lives in the macOS Keychain under the service `com.nativeview.alpaca`.

## Add an Alpaca key

1. Create a free Alpaca account and generate a paper or live API key id and secret.
2. Open nativeView, Settings (Cmd+,), enter the key id and secret, Save to Keychain.
3. US symbols reconnect on their own. Clear removes the key from the Keychain.

Without a key, US symbols show "Add an Alpaca key in Settings" instead of a chart.

## Not built

- Binance: blocked (HTTP 451) from the build machine, so there is no adapter.
- Polygon: planned, not implemented.
- Alerts only evaluate while the app is running.
- Free feeds are single-venue (Alpaca IEX is a slice of US volume) and for personal use. Check each provider's terms before anything else.
- Coinbase and Alpaca history is limited to 300 bars per request. No drawing tools, no multi-chart layouts, no app icon.
