# Alerts

A price alert tells you when a symbol trades at or through a level you care about, so you do not have to watch the chart. This page shows you how to set one, what happens when it fires, and its one big limit.

!!! warning "Alerts work only while nativeView is open"

    nativeView checks alerts against live prices inside the app. If you quit the app, no alert fires. Closing the window also quits nativeView. To keep alerts running in the background, minimize the window with ++cmd+m++ or hide the app with ++cmd+h++.

## Set an alert on the chart

1. Right-click the price chart at the level you want.
2. Choose **Add alert at** followed by the price.

nativeView picks the direction for you. A level above the latest price becomes an **above** alert, and a level below it becomes a **below** alert.

## Set an alert by price

1. Click the bell button in the top right corner of the window. The **Alerts** panel opens for the symbol on screen.
2. Choose **Above** or **Below**.
3. Type the price. The field starts with the latest price, so you can edit it.
4. Click **Add**, or press ++return++.

The panel lists every alert for the symbol. Each one says **Armed** while it waits, or **Fired** with the date and time it went off. Click the trash button to delete an alert.

## Alerts on the chart

Every alert for the symbol is drawn on the chart as a dashed line with a bell tag on the price axis. Armed alerts are orange. Fired alerts are dimmed grey.

<figure markdown="span">
  ![An hourly Ethereum chart with an orange dashed alert line above the latest price and a dimmed grey alert line below it](../assets/screenshots/chart-alerts-light.png#only-light)
  ![An hourly Ethereum chart with an orange dashed alert line above the latest price and a dimmed grey alert line below it](../assets/screenshots/chart-alerts-dark.png#only-dark)
  <figcaption>An armed alert above the price (orange) and a fired alert below it (grey). Sample data.</figcaption>
</figure>

## When an alert fires

An **above** alert fires when a trade happens at or above your level. A **below** alert fires when a trade happens at or below it. Then:

- A banner drops in at the top of the nativeView window, for example "BTC-USD crossed above 60,000 (now 60,012)". It disappears after ten seconds, or click the **×** to close it.
- A Mac notification titled **Price alert** shows the same text, with a sound. You see it only if you allowed notifications. See [Allow notifications](../get-started/install.md#allow-notifications).
- The alert changes to **Fired** and stays in the list until you delete it.

Each alert fires once. To watch the same level again, add a new alert.

If the price is already past your level when you add the alert, it fires on the next trade.

## Good to know

- nativeView checks alerts for every symbol on your watchlist, not only the one on screen.
- US stock alerts need a working Alpaca key, because the price comes from Alpaca. See [Add US stocks](../get-started/us-stocks.md).
- The free feeds show trades from one venue. A level can trade on another exchange and not on the one nativeView watches.
- Removing a symbol from the watchlist deletes its alerts.
- Claude can list, create and delete alerts for you when you ask. See [What Claude can do](../claude/what-claude-can-do.md).
