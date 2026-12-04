# Add US stocks

Crypto works without any setup. US stocks and ETFs need a free API key from Alpaca, a US broker that offers free market data. This page shows you how to get the key, where to enter it, and what the free data covers.

## Get a free Alpaca key

1. Create a free account at [alpaca.markets](https://alpaca.markets). A paper trading account is enough. You do not need to fund anything.
2. In your Alpaca dashboard, find the API keys section and generate a new key.
3. Copy the **Key ID** and the **Secret**. Alpaca may show the secret only once, so copy it right away.

nativeView uses the key only to read market data. It cannot place orders.

## Enter the key in nativeView

1. Open **nativeView** > **Settings**, or press ++cmd+comma++.
2. Under **Alpaca market data**, paste the key into **Key ID** and the secret into **Secret**.
3. Click **Save to Keychain**.

nativeView shows **Key saved** and reconnects your US symbols on its own. The **US Equities · Alpaca IEX** group in the watchlist turns **Live** within a few seconds.

The key is stored in your macOS Keychain, not in a file. It leaves your Mac only in requests to Alpaca. To remove it, open Settings and click **Clear**.

!!! info "Without a key"

    US stocks stay on your watchlist, but their rows say **Add key** and the chart says **Alpaca key needed**. Click **Open Settings** on the chart to add the key.

## What the free IEX feed is

Alpaca's free data comes from IEX, one of the US stock exchanges. You see trades that happened on IEX only.

- Prices track the market closely, but can differ slightly from the price your broker shows. Your broker combines trades from every exchange.
- Volume bars show IEX volume only. That is a small share of the total volume traded in a stock, so read volume as a relative measure. Compare a bar to the bars around it, not to the volume number on another site.
- The data is for your personal use. Check Alpaca's terms before you use it for anything else.

<figure markdown="span">
  ![A five-minute Apple chart over two trading sessions, with a bold date label where the second session starts and no gap for the night between them](../assets/screenshots/chart-stock-5m-light.png#only-light)
  ![A five-minute Apple chart over two trading sessions, with a bold date label where the second session starts and no gap for the night between them](../assets/screenshots/chart-stock-5m-dark.png#only-dark)
  <figcaption>A stock on the 5-minute chart. The closed market overnight takes no space, and a bold date marks the new session. Sample data.</figcaption>
</figure>

## When markets are closed

Outside trading hours the last price stays where the last trade left it. The chart skips nights, weekends and holidays, so candles from one session sit right next to the next one.

## Next step

[Learn to read the chart](../charts/reading-the-chart.md){ .md-button .md-button--primary }
