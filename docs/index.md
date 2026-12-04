---
title: Mac charts with Claude beside them
hide:
  - navigation
  - toc
---

<div class="nv-hero" markdown>

# Tickwise

<p class="nv-pitch">A native Mac charting app for crypto and US stocks, with Claude in a panel next to your chart. Ask about what you see, and let Claude pull the numbers and set your alerts.</p>

[Download for Mac](https://github.com/omarmahamid/tickwise/releases/latest/download/Tickwise.dmg){ .md-button .md-button--primary }
[Get started](get-started/install.md){ .md-button }

<p class="nv-requirements">macOS 14 or later on an Apple Silicon Mac</p>

<p class="nv-pills"><span>No account</span><span>Stays on your Mac</span><span>Light and dark</span><span>Claude built in</span></p>

</div>

<figure class="nv-shot" markdown="span">
  ![The Tickwise window with a watchlist of crypto and US stocks on the left and a live candlestick chart on the right](assets/screenshots/hero.png#only-light)
  ![The Tickwise window in dark mode with a watchlist of crypto and US stocks on the left and a live candlestick chart on the right](assets/screenshots/hero-dark.png#only-dark)
  <figcaption>The real app on a live chart. Crypto and US stocks share one watchlist.</figcaption>
</figure>

## What you get

<div class="grid cards" markdown>

-   :material-chart-box-outline:{ .lg .middle } __Live charts__

    ---

    Candles or a line, five intervals from one minute to one day, a crosshair with exact prices, and up to 2,000 bars of history as you scroll back.

    [:octicons-arrow-right-24: Reading the chart](charts/reading-the-chart.md)

-   :material-chart-bell-curve-cumulative:{ .lg .middle } __Seven indicators__

    ---

    EMA 20, EMA 50, VWAP, Bollinger Bands, Volume, RSI and MACD, all in one menu, with a legend that shows their current values.

    [:octicons-arrow-right-24: Indicators](charts/indicators.md)

-   :material-bell-ring-outline:{ .lg .middle } __Price alerts__

    ---

    Set an alert above or below a price, or right-click the chart at a level. You get a banner in the app and a Mac notification.

    [:octicons-arrow-right-24: Alerts](charts/alerts.md)

-   :material-creation-outline:{ .lg .middle } __Claude next to the chart__

    ---

    Chat with Claude in a side panel. Attach the chart when you want a second opinion on it, or ask it to analyze the chart in one click.

    [:octicons-arrow-right-24: Meet Claude in Tickwise](claude/meet-claude.md)

-   :material-tools:{ .lg .middle } __Claude can use the app__

    ---

    Claude can read your watchlist, fetch history and indicators for any symbol, switch your chart, and create or delete alerts when you ask.

    [:octicons-arrow-right-24: What Claude can do](claude/what-claude-can-do.md)

-   :material-laptop:{ .lg .middle } __Stays on your Mac__

    ---

    No account, no cloud and no telemetry. Your watchlist, alerts and price history live in files on your Mac.

    [:octicons-arrow-right-24: Your data and privacy](privacy.md)

</div>

## Ask Claude about your chart

Open the Claude panel with the sparkles button and talk to it the way you would talk to a trading friend. Claude answers from the data in Tickwise. It reads quotes, candles and indicators through the app, so it does not need to guess a price.

<div class="grid" markdown>

<figure markdown="span">
  ![A Claude reply in Tickwise with a trend summary, support level and a list of things to check](assets/screenshots/claude-reply-light.png#only-light)
  ![A Claude reply in Tickwise with a trend summary, support level and a list of things to check](assets/screenshots/claude-reply-dark.png#only-dark)
  <figcaption>Replies come back as short, formatted notes. This sample reply is drawn from fixed text, not a live market.</figcaption>
</figure>

<figure markdown="span">
  ![The Claude panel showing one line per step, including a get_bars call for Apple daily candles](assets/screenshots/claude-tools-light.png#only-light)
  ![The Claude panel showing one line per step, including a get_bars call for Apple daily candles](assets/screenshots/claude-tools-dark.png#only-dark)
  <figcaption>Each step Claude takes shows as one line. Click a line to see what went in and what came back. Sample data.</figcaption>
</figure>

</div>

Some things you can type:

- "Analyze this chart. Where are support and resistance?"
- "Which coins on my watchlist are above their 50 EMA on the hourly?"
- "Set an alert if NVDA falls below 140."

[More prompt ideas](claude/prompt-ideas.md){ .md-button }

## What you need

- A Mac with Apple Silicon and macOS 14 or later.
- Nothing else for crypto. Prices come from Coinbase with no account or key.
- A free Alpaca API key for US stocks. You enter it once in Settings, and Tickwise keeps it in your macOS Keychain. See [Add US stocks](get-started/us-stocks.md).
- For the Claude panel, Claude Code and Node.js installed on your Mac, and a Claude subscription or API account. See [Meet Claude in Tickwise](claude/meet-claude.md).

## What it does not do

Tickwise is a charting app for one person on one Mac. It does not place orders or connect to a broker. It has no drawing tools, no multi-chart layouts, no log scale and no options data. It runs only on the Mac for now. Alerts fire only while the app is open.

!!! note "Not investment advice"

    Tickwise and Claude help you look at prices and talk through what you see. Nothing in the app or on this site is investment advice. Free data feeds can be delayed, partial or wrong.
