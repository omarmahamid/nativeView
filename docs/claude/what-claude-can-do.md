# What Claude can do

nativeView gives Claude nine tools. Each tool is one action in the app, such as reading your watchlist or setting an alert. Claude decides when a question needs one, and you see every call as a line in the conversation.

!!! note "Not investment advice"

    The tools give Claude real data from the app. They do not make its conclusions right. Treat every answer as a starting point for your own judgment.

## Read market data

These tools only read. They never change anything in the app.

| When you ask something like | Claude uses | What it gets |
|---|---|---|
| "How is my watchlist doing?" | `get_watchlist` | Every symbol on your watchlist with its latest price, the time of that price, the change, and whether each feed is live. |
| "Where is ETH right now?" | `get_quote` | The latest price of one watchlist symbol. If the symbol is not on your watchlist, the tool says so instead of guessing. |
| "Show me the last two weeks of AAPL on the daily." | `get_bars` | Up to 300 candles for any symbol and interval, oldest first, with the indicator values on request. The symbol does not have to be on your watchlist. |
| "Is SOL overbought on the hourly?" | `get_indicators` | The latest EMA 20, EMA 50, VWAP, RSI 14, Bollinger Bands and MACD for a symbol and interval, plus the last close, the high and low, and the change over the last 300 candles. |
| "What am I looking at?" | `get_chart_state` | The symbol and interval on your screen, and which indicators are on. |
| "Which alerts do I have?" | `list_alerts` | Every alert with its symbol, direction, price and state. |

## Change the app

These tools change what you see or which alerts you have. nativeView tells Claude to use them only when you ask.

| When you ask something like | Claude uses | What happens |
|---|---|---|
| "Put TSLA on the 15 minute chart." | `show_chart` | The chart switches to that symbol, and to the interval if you named one. If the symbol is not on your watchlist, it is added. |
| "Alert me if BTC goes above 70,000." | `create_alert` | A new above or below alert appears on the chart and in the Alerts panel. The symbol must be on your watchlist. Claude can add it first with `show_chart`. |
| "Delete my old NVDA alert." | `delete_alert` | The alert is removed. Claude finds it with `list_alerts` first. |

An alert that Claude creates is an ordinary alert. It fires only while nativeView is open, like any other. See [Alerts](../charts/alerts.md).

## Claude asks before it acts

Claude Code asks your permission before it runs a tool, depending on the permission mode you pick. A row appears under the step with the choices Claude Code offers. These are **Yes** and **No**, and for many tools a third choice that starts with **Yes, and don't ask again**.

<figure markdown="span" class="panel">
  ![A permission row in the Claude panel with the buttons Yes, Yes always and No under a pending step](../assets/screenshots/claude-permission-light.png#only-light){ width="460" }
  ![A permission row in the Claude panel with the buttons Yes, Yes always and No under a pending step](../assets/screenshots/claude-permission-dark.png#only-dark){ width="460" }
  <figcaption>A pending permission in a sample conversation. The exact choices come from Claude Code and depend on the tool.</figcaption>
</figure>

- Press ++return++ to allow once, or ++esc++ to refuse.
- A **Yes, and don't ask again** choice tells Claude Code to stop asking about that tool.
- The permission mode menu at the bottom of the panel decides how often Claude asks. See [Models, modes and sessions](models-modes-sessions.md).

A reasonable setup is to allow the read-only tools freely and keep an eye on `show_chart`, `create_alert` and `delete_alert`.

## Follow along

Every tool call shows as one line, with a check mark when it worked and a cross when it failed. Click a line to see what Claude asked for and what came back.

<figure markdown="span" class="panel">
  ![The Claude panel answering "How did AAPL do over the last two weeks?" with step lines for reading a chart file, a get_bars call and a shell command with its output](../assets/screenshots/claude-tools-light.png#only-light){ width="460" }
  ![The Claude panel answering "How did AAPL do over the last two weeks?" with step lines for reading a chart file, a get_bars call and a shell command with its output](../assets/screenshots/claude-tools-dark.png#only-dark){ width="460" }
  <figcaption>One line per step, with one step opened to show its output. A second message waits in line below. Sample data.</figcaption>
</figure>

## Claude Code's own tools

Claude Code also has tools of its own, such as reading files, running commands on your Mac and fetching web pages. Claude may use them, for example to work through a long list of candles. They follow the same permission rules. nativeView keeps a working folder for Claude with a copy of your watchlist prices and the chart on screen, which Claude can read when the nativeView tools are not available.

## When the tools are not available

The tools read from the running app. If nativeView is not open, every tool answers "nativeView is not running. Open the app and try again." This matters only when you use the tools from Claude Code in Terminal. See [Use nativeView from the terminal](terminal.md).

US stock data needs your Alpaca key. Without it, the tools tell Claude the key is missing, and Claude can tell you.

For the exact names and options of each tool, see the [Tool reference](../under-the-hood/tool-reference.md).
