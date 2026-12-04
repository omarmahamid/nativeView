# nativeView

A native macOS market-charting app in SwiftUI that replaces the TradingView desktop app for personal use. Every price provider is normalized into one `Quote` and one `Bar` type inside `MarketCore` before the UI sees it, so providers can be swapped without touching a view.

- Watchlist with live prices and percent change, per-venue feed status, add and remove symbols.
- Chart (Swift Charts, bar-index axis so closed markets leave no gaps), intervals 1m to 1d, candles or close line.
  - Axis labels show times with the date at every day change (daily charts show months and the year), all in your local time zone.
  - Hover for a crosshair with price and time tags and an OHLC readout with the bar's change percent. A last-price line and tag follow the live ticks, and the visible high and low are marked.
  - Scroll horizontally (or shift-scroll) to pan, pinch or command-scroll to zoom between 20 bars and everything loaded, anchored at the pointer. The price axis rescales to the visible bars and a Latest button jumps back to the newest bar.
  - Panning to the left edge loads the next older page of bars (300 per page, cached in `bars.sqlite`) up to 2,000 loaded bars.
  - Indicators menu: EMA 20, EMA 50, VWAP, Bollinger Bands (20, 2), Volume, RSI 14, MACD (12, 26, 9). The enabled set and the chart style are remembered.
  - Alerts for the symbol are dashed lines with a bell tag (fired ones are dimmed). Right-click the price pane to add an alert at the pointer price.
- Price alerts (above or below) with in-app banner and system notification. Add Symbol accepts a bare ticker: a dash (BTC-USD) means Coinbase, anything else is a US equity, and `VENUE:TICKER` still works.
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
swift run nativeView --snapshot DIR  # render fixed scenes offscreen to PNGs in DIR, then exit
```

`--snapshot DIR` needs no network, Keychain or window. It draws every chart scene (intraday and daily axes, all indicators, line style, hover, zoom, alerts, sub-dollar price), the Claude Markdown transcript, the Claude panel (casual chat, tool rows with an expanded one, a pending permission, the slash menu, the status line, an agent that advertises nothing) and the Add Symbol sheet from seeded synthetic data, in light and dark, at 2x. Menus are drawn as plain labels because ImageRenderer cannot draw them.

There is no test target because XCTest is absent and Swift Testing runs nothing with Command Line Tools only. `nativeview-check` is the test suite.

## Claude panel

The sparkles button next to the bell opens a panel that talks to Claude over the Agent Client Protocol (ACP, version 1). Press Start Claude and nativeView runs the ACP adapter (`npx -y @agentclientprotocol/claude-agent-acp` by default) through your login shell (`/bin/zsh -lic`), so it finds node the way your terminal does and reuses your existing Claude Code login. If you are signed out, run `claude /login` in Terminal and press Retry. The first start can take a minute while npx downloads the adapter. Change the command in Settings, Agent.

It is a plain chat, laid out like Claude Code: one column, your message as a tinted `>` line, Claude's reply as Markdown, one quiet line per tool call (click it for the input fields and the output). Messages carry only what you type. Say "whats up ?" and you get a casual answer.

- Chart context is explicit. The paperclip Chart button in the status line attaches the chart on screen (summary, last 30 bars, CSV link) to your next message only and switches itself off. The wand button, or `/analyze` in the slash menu, sends a fixed analysis prompt with the chart attached.
- Claude reaches live data itself through the `nativeview` MCP tools (below). The workspace `~/Library/Application Support/nativeView/agent-workspace/` is also the session's working directory. Every send rewrites `market.json` and `charts/<VENUE>_<TICKER>_<interval>.csv` there as a fallback, and `CLAUDE.md` tells Claude to chat naturally and use the tools first. `CLAUDE.md` is replaced only while it still equals an earlier shipped version, so your edits are kept.
- Composer: Return sends, Shift-Return inserts a line break at the cursor, Up in an empty field recalls the previous prompt, Escape cancels a running turn. You can keep typing while Claude works, Return queues the message and it goes out when the turn ends (Escape hands queued messages back to the field). `/` opens the agent's slash commands, filtered as you type.
- A permission request is one inline row under the tool line. Return picks the first allow-once option (the first allow option if there is none), Escape the first reject option.
- The status line under the composer shows model, effort and permission mode as small menus, context usage on the right, and cost only when the agent reports it. The header shows the session title and a menu of earlier sessions for this workspace. Your last model, effort and mode are re-applied to each new session while the agent still offers them, and Resume last session reopens the previous conversation.

Everything except the chat itself is driven by what the agent advertises. No model list is built in. A control appears only when the agent offers it:

- Model, effort, mode: session config options with the categories `model`, `thought_level` and `mode` (set with `session/set_config_option`), or the plain `modes` list (`session/set_mode`). Any other select or boolean option goes into a "More" menu and anything else is ignored.
- Slash commands: `available_commands_update`. Title: `session_info_update`. Usage and cost: `usage_update`.
- Earlier sessions: `session/list`, reopened with `session/load` (replays the history into the transcript) or `session/resume` (no replay). Without the list capability there is no sessions menu.

## MCP tools

```
Claude  <-- MCP over stdio -->  nativeview-mcp (thin, stateless)  <-- JSON lines, Unix socket -->  nativeView app
```

The app owns the feeds, the Alpaca key, the bar cache, the quotes, the alerts and the chart. `nativeview-mcp` holds no data, no credentials and no network access: it turns each MCP tool call into one request on the app's socket (`tools.sock`, or `$NATIVEVIEW_SOCKET`) and relays the answer. nativeView must be running, otherwise every tool returns "nativeView is not running. Open the app and try again."

- `get_watchlist`: every watchlist symbol with latest price, quote time, change fraction and feed status per venue.
- `get_quote(symbol)`: latest quote for one watchlist symbol, or a plain statement that it is not on the watchlist.
- `get_bars(symbol, interval, limit, include_indicators)`: CSV candles (with the same indicator columns as the chart export when asked), oldest first, for any symbol. Interval is 1m, 5m, 15m, 1h or 1d, limit is 1 to 300 (default 120). Served by the app's own feed and written to the bar cache.
- `get_indicators(symbol, interval)`: latest EMA 20, EMA 50, VWAP, RSI 14, Bollinger Bands, MACD, last close, period high and low, percent change over the last 300 bars.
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
- `agent-workspace/`: fallback files Claude can read, rewritten on every message.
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
- Coinbase and Alpaca return at most 300 bars per request, so the chart pages older history 300 bars at a time up to 2,000 bars, and the MCP tools stay at 300. No drawing tools, no multi-chart layouts, no app icon.
