# Tool reference

nativeView serves nine tools to Claude Code over MCP, through the `nativeview-mcp` server. The definitions live in `Sources/MarketTools/ToolRegistry.swift`. For what each tool means to a trader, see [What Claude can do](../claude/what-claude-can-do.md).

## Conventions

- **Symbols** are `VENUE:TICKER`, for example `COINBASE:BTC-USD` for crypto or `US:AAPL` for a US equity.
- **Intervals** are `1m`, `5m`, `15m`, `1h` or `1d`.
- **Read-only** tools carry the MCP `readOnlyHint` annotation. The other three change what the user sees or which alerts exist.
- US symbols need the Alpaca key saved in the app. Without it the tools say that the key is missing.
- Every tool needs the app to be running. Otherwise the result is "nativeView is not running. Open the app and try again."

## Tools

| Tool | Arguments | Read-only | Result |
|---|---|---|---|
| `get_watchlist` | none | yes | Every watchlist symbol with its latest price, quote time, change fraction since the reference price, and the status of each feed. |
| `get_quote` | `symbol` (required) | yes | The latest quote for one watchlist symbol, or a plain statement that the symbol is not on the watchlist. |
| `get_bars` | `symbol` (required), `interval` (required), `limit` (integer 1 to 300, default 120), `include_indicators` (boolean, default false) | yes | OHLCV candles as CSV with a header, oldest first. Works for symbols that are not on the watchlist. Served by the app's feed and written to the candle cache. |
| `get_indicators` | `symbol` (required), `interval` (required) | yes | Latest EMA 20, EMA 50, VWAP, RSI 14, Bollinger Bands and MACD, plus last close, period high and low, and percent change over the most recent 300 bars. |
| `get_chart_state` | none | yes | The symbol and interval on screen and which overlays are on. |
| `show_chart` | `symbol` (required), `interval` (optional) | no | Puts the symbol on screen, adding it to the watchlist if it is absent, and optionally switches the interval. |
| `list_alerts` | none | yes | Every alert rule with its id, symbol, direction, price and state, armed or fired. |
| `create_alert` | `symbol` (required), `direction` (required, `above` or `below`), `price` (required, greater than 0) | no | Creates an alert that fires once when the price reaches the level while the app runs. The symbol must be on the watchlist. |
| `delete_alert` | `id` (required, from `list_alerts`) | no | Deletes one alert. |

## Indicator columns

With `include_indicators` set, `get_bars` adds these columns after `time_utc,open,high,low,close,volume`:

`ema20`, `ema50`, `vwap`, `rsi14`, `bb_upper`, `bb_mid`, `bb_lower`, `macd`, `macd_signal`, `macd_hist`

An empty cell means the indicator has not warmed up yet. On intraday intervals VWAP restarts every UTC day. Bollinger Bands use a 20-bar simple average and 2 standard deviations. MACD uses 12, 26 and 9 bar exponential averages.

## Register the server by hand

The Claude panel registers the server for each session on its own. For Claude Code in Terminal, copy the command from **Settings** > **Agent**, or run:

```sh
claude mcp add --scope user nativeview -- "/Applications/nativeView.app/Contents/MacOS/nativeview-mcp"
```

Adjust the path if the app lives elsewhere. Leave out `--scope user` to register the server for the current folder only, which is what the command in Settings does.
