# Indicators

nativeView has seven indicators. This page explains what each one shows, how traders commonly read it, and where it misleads.

!!! note "Not investment advice"

    The readings below describe common practice. No indicator predicts price, and none of this is a recommendation to buy or sell.

## Turn indicators on and off

Open the **Indicators** menu above the chart and click an indicator to turn it on or off.

- **Overlays** draw on the price chart: EMA 20, EMA 50, VWAP and Bollinger Bands.
- **Panes** get their own strip under the chart: Volume, RSI 14 and MACD.

The first time you open nativeView, EMA 20 and Volume are on. nativeView remembers your choice between launches, and the same set applies to every symbol.

Each overlay and pane has a legend in its top left corner with the indicator's current value. When you hover over a candle, the legend shows the values at that candle instead.

<figure markdown="span">
  ![An hourly Ethereum chart with EMA 20, EMA 50, VWAP and Bollinger Bands on the price chart, and Volume, RSI 14 and MACD panes below](../assets/screenshots/chart-indicators-light.png#only-light)
  ![An hourly Ethereum chart with EMA 20, EMA 50, VWAP and Bollinger Bands on the price chart, and Volume, RSI 14 and MACD panes below](../assets/screenshots/chart-indicators-dark.png#only-dark)
  <figcaption>All seven indicators on one hourly chart. Sample data.</figcaption>
</figure>

An indicator needs a number of candles before it has a value. For example, EMA 50 needs 50 candles. On a chart with little history, the first part of the line is missing.

## EMA 20 and EMA 50

**What it shows.** An exponential moving average (EMA) is the average closing price over the last 20 or 50 candles. It gives recent candles more weight than older ones, so it turns sooner than a simple average. EMA 20 is blue and EMA 50 is purple.

**How traders read it.**

- Price above a rising EMA suggests an uptrend. Price below a falling EMA suggests a downtrend.
- EMA 20 follows the short-term trend and EMA 50 a longer one. When EMA 20 crosses above EMA 50, many traders take it as a sign of strength. A cross below is a sign of weakness.
- In a trend, pullbacks often pause near the EMA, so traders watch it as a moving support or resistance level.

**Caution.** An EMA describes the past. It always turns after the price does. In a sideways market, price crosses back and forth and the crossovers mean little.

## VWAP

**What it shows.** The volume-weighted average price (VWAP) is the average price of the day, with each candle weighted by how much traded in it. The line is orange.

**How traders read it.**

- Intraday traders use VWAP as the day's fair price. When price is above VWAP, it is above the average price paid today, and traders read that as buyers in control. Below VWAP, they read it as sellers in control.
- Traders often watch VWAP as a level where price may pause or turn during the day.

**Caution.**

- On intraday charts, VWAP starts over at midnight UTC every day. For a US stock that falls between sessions. For crypto, it may not match your own idea of when the day starts.
- On the **1d** chart VWAP does not reset. It averages every daily candle loaded.
- VWAP uses the volume nativeView receives. For US stocks that is IEX volume only, so the line can differ from a VWAP on another platform.

<figure markdown="span">
  ![A five-minute Apple chart where the orange VWAP line ends at the end of one session and starts again at the next](../assets/screenshots/chart-stock-5m-light.png#only-light)
  ![A five-minute Apple chart where the orange VWAP line ends at the end of one session and starts again at the next](../assets/screenshots/chart-stock-5m-dark.png#only-dark)
  <figcaption>VWAP (orange) starts over for the new session, while EMA 20 (blue) carries on. Sample data.</figcaption>
</figure>

## Bollinger Bands (20, 2)

**What it shows.** The middle line is the simple average of the last 20 closes. The upper and lower bands sit two standard deviations above and below it. Standard deviation measures how widely prices have spread, so the bands widen when price swings more and narrow when it calms down. The bands are teal, with the area between them shaded.

**How traders read it.**

- Narrow bands, often called a squeeze, mean volatility is low. Traders watch for a larger move to follow.
- In a strong trend, price can ride along the upper or lower band for many candles.
- In a range, a touch of the outer band followed by a return toward the middle line is a common pattern.

**Caution.** A touch of a band is not a signal on its own. Price can keep walking along a band, and the bands only describe recent volatility, not a limit.

## Volume

**What it shows.** Each bar is the amount traded during that candle. A bar is green when its candle closed at or above its open, and red when it closed lower.

**How traders read it.**

- A price move on rising volume has more participation behind it than the same move on thin volume.
- A volume spike often marks news, a breakout or a turning point.

**Caution.** nativeView shows the volume of one venue. Crypto volume is Coinbase volume only. US stock volume is IEX volume only, a small share of the whole market. Compare bars with each other, not with volume figures from other sites.

## RSI 14

**What it shows.** The relative strength index (RSI) compares the size of recent gains with recent losses over 14 candles, on a scale from 0 to 100. The pane shades the zone between 30 and 70 and marks 50.

**How traders read it.**

- Above 70 is commonly called overbought, and below 30 oversold.
- Many traders read 50 as the dividing line between upward and downward momentum.
- A divergence is when price makes a new high but RSI makes a lower high, or the reverse at a low. Traders take it as a sign that momentum is fading.

**Caution.** In a strong trend RSI can stay above 70 or below 30 for a long time. Overbought does not mean the price must fall.

## MACD (12, 26, 9)

**What it shows.** MACD measures the gap between a 12-candle and a 26-candle EMA. The pane has three parts:

- The MACD line (blue) is the 12 EMA minus the 26 EMA.
- The signal line (orange) is a 9-candle EMA of the MACD line.
- The histogram is the gap between the two lines. Its bars are green above zero and red below.

**How traders read it.**

- When the MACD line crosses above the signal line, momentum is turning up. A cross below means it is turning down.
- When the MACD line crosses zero, the 12 EMA has crossed the 26 EMA.
- A shrinking histogram shows that momentum is fading before the lines actually cross.

**Caution.** MACD is built from moving averages, so it lags the price. In sideways markets it crosses often and gives many false starts.

## Ask Claude about an indicator

If a reading is unclear, ask Claude in the side panel. For example: "What is RSI saying on this chart, and how much weight would you give it?" See [Prompt ideas](../claude/prompt-ideas.md).
