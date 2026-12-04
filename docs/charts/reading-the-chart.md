# Reading the chart

This page explains each part of the nativeView chart and how to move around in it.

<figure markdown="span">
  ![An hourly Ethereum chart with the crosshair over one candle, a price tag on the right axis, a time tag on the bottom axis, and the open, high, low and close of that candle in the line above the chart](../assets/screenshots/chart-crosshair-light.png#only-light)
  ![An hourly Ethereum chart with the crosshair over one candle, a price tag on the right axis, a time tag on the bottom axis, and the open, high, low and close of that candle in the line above the chart](../assets/screenshots/chart-crosshair-dark.png#only-dark)
  <figcaption>The crosshair over one hourly candle. The line above the chart shows that candle's numbers. Sample data.</figcaption>
</figure>

## Candles

Each candle covers one interval, for example five minutes on the **5m** chart.

- The body runs from the open to the close.
- The thin wicks reach the highest and lowest price in that interval.
- A green candle closed at or above its open. A red candle closed below its open.

Switch to **Line** above the chart if you want a single line through the closing prices instead.

## The price header

The top of the chart shows the ticker, its name, the latest price in large type, the change, and the feed status. The change is the same one the watchlist shows. For crypto it is against the price 24 hours ago, and for US stocks it is against the previous day's close.

## The bar readout

The line just above the chart shows the date and time, open (**O**), high (**H**), low (**L**), close (**C**), the change from the previous close, and the volume (**Vol**). It shows the candle under your pointer, or the latest candle when your pointer is elsewhere.

## The last-price line

A dashed line runs across the chart at the latest price, with a price tag on the right axis. It moves with every new trade. The tag is green when the latest price is at or above the previous candle's close, and red when it is lower.

## The crosshair

Move the pointer over the chart to see the crosshair. A tag on the right axis shows the exact price at the pointer, and a tag on the bottom axis shows the time of the candle under it. The crosshair spans the indicator panes below the chart too.

## High and low markers

Small arrows mark the highest high and the lowest low among the candles on screen, with their prices. The markers move as you scroll or zoom, so they always describe the part of the chart you are looking at.

## The time axis

Times are in your Mac's time zone. Where a new day starts, the axis shows the date in bold and a vertical line marks the change of day. On the **1d** chart the axis shows months, and the year where it changes.

When a market is closed, the chart leaves no gap. The last candle before the close sits right next to the first candle after the open.

## Move around

| To | Do this |
|---|---|
| Scroll back and forward in time | Swipe sideways with two fingers on the trackpad. With a mouse, hold ++shift++ and scroll. |
| Zoom in and out | Pinch on the trackpad, or hold ++cmd++ and scroll. The zoom centres on your pointer. |
| Jump back to the newest candle | Click **Latest** in the top right corner of the chart. It appears once you scroll away. |

You can zoom in to 20 candles, and out to every candle loaded. The price axis rescales to fit the candles on screen.

<figure markdown="span">
  ![An hourly Ethereum chart zoomed in to about thirty candles, with the Latest button in the top right corner](../assets/screenshots/chart-zoomed-light.png#only-light)
  ![An hourly Ethereum chart zoomed in to about thirty candles, with the Latest button in the top right corner](../assets/screenshots/chart-zoomed-dark.png#only-dark)
  <figcaption>Zoomed in and scrolled back. Click Latest to return to the newest candle. Sample data.</figcaption>
</figure>

## History

A chart opens with recent candles. When you scroll to the left edge, nativeView loads older candles, 300 at a time, up to 2,000 candles per chart.

nativeView keeps the candles it loads in a small database on your Mac. The next time you open the same chart, it appears at once from that copy and then updates from the live feed. If you are offline, the chart shows the saved candles with a note that they are cached.

## Line style

<figure markdown="span">
  ![An hourly Ethereum chart drawn as a single closing-price line, with the EMA 20 line and volume below](../assets/screenshots/chart-line-light.png#only-light)
  ![An hourly Ethereum chart drawn as a single closing-price line, with the EMA 20 line and volume below](../assets/screenshots/chart-line-dark.png#only-dark)
  <figcaption>The same chart as a line of closing prices. Sample data.</figcaption>
</figure>

## Next steps

- Add moving averages and oscillators in [Indicators](indicators.md).
- Mark levels with [Alerts](alerts.md).
