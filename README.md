<div align="center">

<h1>Tickwise</h1>

<p><strong>Charts for crypto and US stocks on your Mac, with Claude right next to them.</strong></p>

<p>
<img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white">
<img alt="Apple Silicon" src="https://img.shields.io/badge/Apple_Silicon-M1_and_later-111111">
<a href="https://omarmahamid.github.io/tickwise/"><img alt="Documentation" src="https://img.shields.io/badge/docs-read_the_guide-0A84FF"></a>
</p>

<p>
<a href="https://github.com/omarmahamid/tickwise/releases/latest/download/Tickwise.dmg"><img alt="Download for Mac" src="https://img.shields.io/badge/Download_for_Mac-.dmg-0A84FF?style=for-the-badge&logo=apple&logoColor=white"></a>
&nbsp;
<a href="https://omarmahamid.github.io/tickwise/"><img alt="Read the docs" src="https://img.shields.io/badge/Read_the_docs-guide_for_traders-333333?style=for-the-badge"></a>
</p>

</div>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/hero-dark.png">
<img alt="The Tickwise window with a watchlist of crypto and US stocks on the left and a live candlestick chart on the right" src="docs/assets/screenshots/hero.png" width="900">
</picture>
</p>

Tickwise is a native Mac app for watching markets. It streams live prices for crypto and US stocks, draws candlestick charts with the indicators traders use most, and fires price alerts. A Claude panel sits beside the chart. You can ask it about what you see, and it can look up prices, candles and indicators in the app on its own, switch your chart, and set alerts for you.

There is no account, no cloud and no telemetry. Your watchlist, alerts and price history stay on your Mac.

## A quick tour

### Live charts

Choose candles or a line, on 1 minute, 5 minute, 15 minute, 1 hour or daily candles. Hover for a crosshair with the exact price and time. Scroll back and older history loads on its own, up to 2,000 candles. Pinch to zoom, and click **Latest** to jump back to now. The visible high and low are marked, and stock charts leave no gaps for nights and weekends.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/chart-crosshair-dark.png">
  <img alt="An hourly chart with the crosshair over one candle, showing its open, high, low and close above the chart" src="docs/assets/screenshots/chart-crosshair-light.png" width="820">
</picture>
<br><sub>The crosshair on an hourly chart. Sample data.</sub>
</p>

### Seven indicators, one menu

Tickwise has EMA 20, EMA 50, VWAP, Bollinger Bands (20, 2), Volume, RSI 14 and MACD (12, 26, 9). Turn them on from the **Indicators** menu. Each one has a legend with its current value, or its value under your pointer.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/chart-indicators-dark.png">
  <img alt="A chart with EMA 20, EMA 50, VWAP and Bollinger Bands on price, and Volume, RSI and MACD panes below" src="docs/assets/screenshots/chart-indicators-light.png" width="820">
</picture>
<br><sub>All seven indicators at once. Sample data.</sub>
</p>

### Alerts you can see

Set an alert above or below a price, or right-click the chart at a level. Alerts show on the chart as dashed lines. When one fires, you get a banner in the app and a Mac notification.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/chart-alerts-dark.png">
  <img alt="A chart with an orange alert line above the price and a dimmed alert line that already fired below it" src="docs/assets/screenshots/chart-alerts-light.png" width="820">
</picture>
<br><sub>An armed alert in orange and a fired one in grey. Sample data.</sub>
</p>

## Talk to Claude about your chart

Click the sparkles button and Claude opens in a panel beside the chart. It runs your own Claude Code with your own Claude login, so there is nothing new to sign up for.

- **Chat freely.** Ask about a move, a pattern or an indicator. Your message carries only what you type.
- **Show it the chart.** Switch on **Chart** and the chart on screen goes with your next message. Or click **Analyze this chart** for a full read of trend, momentum, support and resistance in one click.
- **Let it look things up.** Claude can scan your watchlist, pull price history and indicator values for any symbol, check your alerts, and see what is on your screen. Every step shows as a line in the conversation.
- **Let it act, when you ask.** Claude can switch the chart you are looking at and create or delete alerts. Claude Code asks your permission before it runs a tool, depending on the mode you choose.
- **Pick your model.** Model, effort and permission menus, slash commands, past conversations and context usage appear whenever your Claude Code offers them.

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/claude-reply-dark.png">
  <img alt="A Claude reply with a trend summary, a support level and a list of things to check" src="docs/assets/screenshots/claude-reply-light.png">
</picture>
<br><sub>Short, formatted answers. This sample reply is drawn from fixed text, not a live market.</sub>
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/screenshots/claude-tools-dark.png">
  <img alt="The Claude panel fetching daily Apple candles, with one line per step" src="docs/assets/screenshots/claude-tools-light.png">
</picture>
<br><sub>One line per step. Click a line to see what came back. Sample data.</sub>
</td>
</tr>
</table>

Things you can ask:

> Analyze this chart. Where are support and resistance?

> Which coins on my watchlist are above their 50 EMA on the hourly?

> Set an alert if NVDA falls below 140.

More in the [prompt ideas](https://omarmahamid.github.io/tickwise/claude/prompt-ideas/).

You can also give Claude Code in your terminal the same Tickwise abilities with one command from Settings, through its [MCP](https://omarmahamid.github.io/tickwise/claude/terminal/) tool support.

To use Claude you need Claude Code and Node.js installed on your Mac, and a Claude subscription or API account. Every message uses your own plan.

## Get started in three steps

1. **Download** [Tickwise.dmg](https://github.com/omarmahamid/tickwise/releases/latest/download/Tickwise.dmg) and drag Tickwise into Applications.
2. **Open it.** The app is not signed or notarized by Apple, so macOS blocks the first launch. Allow it once in **System Settings > Privacy & Security > Open Anyway**. On macOS 14 you can also right-click the app and choose **Open**. [Step-by-step guide](https://omarmahamid.github.io/tickwise/get-started/install/).
3. **Add your symbols.** Crypto is live right away, with no account. Click **+** and type a ticker such as `AMD` or `BTC-EUR`. For US stocks, add a free [Alpaca](https://alpaca.markets) API key in Settings. For Claude, click the sparkles button and **Start Claude**.

## Good to know

- **Mac only.** Apple Silicon and macOS 14 or later.
- **Unsigned app.** You approve the first launch of each new version. If you saved an Alpaca key, macOS asks once per version to let Tickwise read it from your Keychain.
- **Free data feeds.** Crypto comes from Coinbase and US stocks from Alpaca's free IEX feed. Each covers a single venue and is for personal use, so prices can differ slightly from your broker's.
- **Alerts need the app open.** They fire only while Tickwise is running.
- **A charting app, not a trading app.** No order entry or broker connection, no drawing tools, no multi-chart layouts, no log scale, no options data, and seven indicators.
- **Stays on your Mac.** Nothing leaves your Mac except requests to Coinbase, Alpaca and, when you use it, your own Claude.

Curious how it works inside? Read [Under the hood](https://omarmahamid.github.io/tickwise/under-the-hood/architecture/).

---

<sub>Tickwise and Claude help you look at markets and talk through what you see. Nothing here is investment advice.</sub>

<sub>Tickwise is an independent project. It is not affiliated with or endorsed by Anthropic, Coinbase or Alpaca.</sub>
