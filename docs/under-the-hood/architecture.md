# System architecture

This page is for readers who want to know how nativeView works inside. You do not need any of it to use the app.

nativeView is a native macOS app written in Swift and SwiftUI, built with the Swift Package Manager and no third-party dependencies. It has one rule at its centre. The running app is the only process that holds the price feeds, the Alpaca key, the candle cache, the alerts and the chart. Everything else, including Claude, asks the app.

## The modules

| Module | Role |
|---|---|
| `MarketCore` | Feed adapters, the normalized `Quote` and `Bar` types, indicators, alerts, the candle cache, chart maths and the export Claude reads. No UI. |
| `nativeView` | The SwiftUI app: watchlist, chart, Alerts panel, Settings and the Claude panel. |
| `AgentClient` | The client side of the Agent Client Protocol, used by the Claude panel. |
| `MarketTools` | The nine tools: their names, arguments, descriptions, and the local socket that serves them from the app. |
| `nativeview-mcp` | A small command-line program that exposes the nine tools to Claude Code over MCP. |
| `nativeview-check` | The test suite, run with `swift run nativeview-check`. |

## The data path

Each price provider has an adapter that turns the provider's own format into two shared types: `Quote`, a price at a time, and `Bar`, one candle. Nothing past the adapter knows which provider a price came from, so a provider can be replaced without touching a view.

```mermaid
flowchart LR
    subgraph Providers
        CB["Coinbase Exchange<br/>REST and WebSocket"]
        AL["Alpaca IEX<br/>REST and WebSocket"]
    end
    CB --> CF["CoinbaseFeed"]
    AL --> AF["AlpacaFeed"]
    CF -->|"Quote stream"| R["FeedRouter<br/>one stream per venue"]
    AF -->|"Quote stream"| R
    R --> M["AppModel"]
    M --> QS["QuoteStore"] --> WL["Watchlist"]
    M --> AE["AlertEngine"] --> N["Banner and<br/>notification"]
    M -->|"live ticks"| CM["ChartModel"]
    CF -->|"Bar pages"| CM
    AF -->|"Bar pages"| CM
    CM <--> BC[("BarCache<br/>bars.sqlite")]
    CM --> CH["Chart and<br/>indicators"]
```

- **Adapters.** `CoinbaseFeed` and `AlpacaFeed` implement one protocol, `MarketFeed`. It has two calls: a stream of quotes for a set of tickers, and a page of bars for a ticker, interval and end time.
- **Router.** `FeedRouter` keeps one streaming connection per venue for the symbols on the watchlist. It reconnects with backoff and reports a status per venue: live, connecting, needs key or failed.
- **App model.** `AppModel` receives every quote. It updates the watchlist prices four times a second, updates the last candle on the chart, and checks the alerts. Alerts live in `alerts.json` and fire through an in-app banner and a macOS notification.
- **Chart.** `ChartModel` shows cached bars from `BarCache` first, then fetches the latest 300 bars from the feed and writes them back to the cache. Scrolling left loads older pages of 300 bars up to 2,000. Offline, it falls back to the cache. Indicators are computed in `MarketCore` from the loaded bars.

The Alpaca key is read from the macOS Keychain, service `com.nativeview.alpaca`, by the Alpaca adapter only.

## The Claude path

The Claude panel does not call a model itself. It runs your own Claude Code as a child process and talks to it over the Agent Client Protocol. Claude Code then reaches back into nativeView through MCP.

```mermaid
flowchart LR
    subgraph Mac["Your Mac"]
        subgraph App["nativeView app"]
            P["Claude panel<br/>(AgentClient)"]
            S["Tool server<br/>tools.sock"]
            D["Feeds, Keychain key,<br/>cache, alerts, chart"]
            S --- D
        end
        A["Claude Code<br/>via the ACP adapter"]
        X["nativeview-mcp"]
        T["Claude Code<br/>in Terminal"]
        Y["nativeview-mcp"]
    end
    AN["Anthropic"]
    P <-->|"ACP<br/>JSON-RPC over stdio"| A
    A <-->|"your Claude login"| AN
    A <-->|"MCP over stdio"| X
    X <-->|"JSON lines over<br/>a local Unix socket"| S
    T <-->|"MCP over stdio"| Y
    Y <-->|"JSON lines over<br/>a local Unix socket"| S
```

### From the panel to Claude Code over ACP

The Agent Client Protocol (ACP) is an open protocol for connecting an app to a coding agent. The app sends prompts and receives the agent's messages, tool calls, permission requests, model and mode options, slash commands and usage, as JSON-RPC messages over the agent's standard input and output.

When you click **Start Claude**, nativeView runs the command from **Settings** > **Agent** through your login shell (`/bin/zsh -lic`), so it finds Node.js the way your Terminal does. The default command is `npx -y @agentclientprotocol/claude-agent-acp`, an adapter that speaks ACP on one side and drives Claude Code with your existing login on the other. nativeView speaks ACP version 1.

Every control in the panel beyond the chat itself comes from what the agent advertises. Model, effort and mode menus come from its session options. Slash commands, the session title, usage and the list of earlier sessions come from its updates. If the agent does not offer a control, the panel does not show it.

### From Claude Code to nativeView over MCP

The Model Context Protocol (MCP) is an open standard for giving an AI model tools and data from outside programs. A program that serves tools is an MCP server. Claude Code starts it, lists its tools, and calls them when the model asks.

`nativeview-mcp` is nativeView's MCP server. It is deliberately thin. It holds no data, no credentials and has no network access. It turns each tool call into one JSON request on the app's socket and relays the answer. Each tool is marked read-only or not, so Claude Code knows which calls change the app.

- The Claude panel registers the server for every session it starts, pointing at the `nativeview-mcp` binary inside the app bundle.
- Terminal Claude Code registers it with the `claude mcp add` command shown in Settings.

### The local socket

The app listens on a Unix domain socket at `~/Library/Application Support/nativeView/tools.sock`. The socket is readable only by your user (mode 0600) and is removed when the app quits. The environment variable `NATIVEVIEW_SOCKET` overrides the path. If the app is not running, `nativeview-mcp` answers every call with "nativeView is not running. Open the app and try again."

### The working folder

Each session's working directory is `~/Library/Application Support/nativeView/agent-workspace/`. Every time you send a message, nativeView rewrites two fallback files there: `market.json`, with the watchlist quotes, feed status and chart on screen, and `charts/<VENUE>_<TICKER>_<interval>.csv`, with every loaded bar and indicator column. A `CLAUDE.md` in the folder tells Claude to chat naturally, to prefer the tools, and to change the app only when asked. nativeView replaces that file only while it still matches a version it shipped, so your own edits stay.

The chart attachment is a plain-text summary with the last 30 bars, sent as an embedded resource when the agent supports one and as a text block otherwise, plus a resource link to the full CSV. It goes into the prompt only when you switch on **Chart** or use **Analyze this chart**.
