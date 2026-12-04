# Your first chart

This page shows you the watchlist, how to add the symbols you trade, and how to switch the chart interval.

## The watchlist

The watchlist on the left groups your symbols by where their prices come from.

- **Crypto · Coinbase** holds crypto pairs such as BTC-USD.
- **US Equities · Alpaca IEX** holds US stocks and ETFs such as AAPL or SPY.

Each group header shows the state of its price feed:

| Status | What it means |
|---|---|
| **Live** | Prices are streaming. |
| **Connecting** | Tickwise is connecting or reconnecting. It retries on its own. |
| **Needs key** | US stocks need an Alpaca key. See [Add US stocks](us-stocks.md). |
| **Offline** | The feed failed. Hold the pointer over the status to read the reason. |

Each row shows the ticker, the name, the last price and the change. For crypto, the change is against the price 24 hours ago. For US stocks, it is against the previous day's close.

Click a row to open its chart.

## Add a symbol

1. Click the **+** button at the top of the watchlist. The **Add Symbol** window opens.
2. Add your symbol in one of two ways:
    - Search the short catalog of popular coins and stocks, click **Add** next to each one you want, then click **Done**.
    - Type a ticker in the bottom field and press ++return++. The window closes and the chart opens.

<figure markdown="span" class="panel">
  ![The Add Symbol window with a catalog of crypto pairs and the ticker ANT typed in the bottom field, with the note that it will be added as a US equity](../assets/screenshots/add-symbol-light.png#only-light){ width="460" }
  ![The Add Symbol window with a catalog of crypto pairs and the ticker ANT typed in the bottom field, with the note that it will be added as a US equity](../assets/screenshots/add-symbol-dark.png#only-dark){ width="460" }
  <figcaption>Type a bare ticker. The line under the field tells you where it will go before you add it.</figcaption>
</figure>

You can type a bare ticker. Tickwise decides where it belongs from its shape:

- A ticker with a dash, such as `BTC-USD` or `ETH-EUR`, is a Coinbase crypto pair.
- Any other ticker, such as `AMD` or `QQQ`, is a US stock.

If you want to be explicit, type the source first, as in `COINBASE:SOL-USD` or `US:MSFT`.

Tickwise does not check a ticker against a full list of every stock and coin. If you mistype one, the chart says that it could not load bars or that no data came back. Remove the symbol and add it again.

## Remove a symbol

Select the symbol and click the **−** button, or press ++delete++. You can also right-click the row and choose **Remove**, followed by the ticker.

!!! warning

    Removing a symbol also deletes the alerts you set on it.

## Pick an interval and a style

Above the chart you find two controls:

- The interval buttons: **1m**, **5m**, **15m**, **1h** and **1d**. Each candle covers that much time. The chart starts on **5m**.
- **Candles** or **Line** on the right. A line chart draws the closing prices only.

The **Indicators** menu sits between them. See [Indicators](../charts/indicators.md).

Tickwise remembers your chart style and your indicators between launches.

## Light or dark

Tickwise follows your Mac's light or dark setting. To choose one yourself, click the half-filled circle in the toolbar and pick **Light** or **Dark**. The same choice is in **Tickwise > Settings**. Pick **System** to follow your Mac again.

## Next steps

- Learn the parts of the chart in [Reading the chart](../charts/reading-the-chart.md).
- Add stocks with [Add US stocks](us-stocks.md).
- Ask Claude about the chart in [Meet Claude in Tickwise](../claude/meet-claude.md).
