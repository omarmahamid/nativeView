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

## Where data is stored

`~/Library/Application Support/nativeView/`

- `bars.sqlite`: cached candles, keyed by symbol, interval and time.
- `watchlist.json`: the watchlist.
- `alerts.json`: alert rules.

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
