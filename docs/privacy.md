# Your data and privacy

nativeView has no account, no server of its own, no cloud sync and no telemetry. This page lists where your prices come from, what nativeView stores, and what leaves your Mac.

## Where prices come from

| Market | Source | What you need |
|---|---|---|
| Crypto | Coinbase Exchange public market data | Nothing. No account and no key. |
| US stocks and ETFs | Alpaca's free IEX feed | Your own free Alpaca API key. |

Both are free feeds for personal use. Each covers one venue, so prices can differ slightly from your broker's, and volume shows that venue's trading only.

## What nativeView stores on your Mac

Everything nativeView keeps is in one folder:

`~/Library/Application Support/nativeView/`

To open it, choose **Go** > **Go to Folder** in Finder and paste the path.

| Item | What it holds |
|---|---|
| `watchlist.json` | Your watchlist. |
| `alerts.json` | Your alerts and whether they fired. |
| `bars.sqlite` | A small database of the candles you have loaded, so charts open fast and work offline. |
| `agent-workspace` | The folder Claude works in, with a copy of your watchlist prices and the chart on screen. |

Your Alpaca key is not in that folder. It is in your macOS Keychain, under the name `com.nativeview.alpaca`. Your chart style, indicator choices and Claude panel choices are kept in the app's macOS preferences.

nativeView is light. It uses about 100 MB of memory and a few percent of the processor while it streams prices, and its folder grows by well under 1 MB in a week of normal use.

## What leaves your Mac

nativeView itself talks to two places:

- **Coinbase**, to get crypto prices and candles.
- **Alpaca**, to get US stock prices and candles. These requests carry your Alpaca key, as Alpaca requires.

When you use the Claude panel, nativeView starts your own Claude Code. Claude Code sends your messages, any chart you attach and the data Claude fetches to Anthropic under your own Claude account, so Claude can answer. That traffic goes through your Claude Code, with your login, on your plan. nativeView does not send it anywhere else and does not keep a copy on any server.

When the Claude panel starts, it also gets a small helper program from npm, the public registry for Node.js packages. The helper connects the panel to your Claude Code.

Nothing else leaves your Mac. There are no analytics, no crash reports and no usage tracking.

## Remove your data

See [How do I uninstall nativeView?](faq.md#how-do-i-uninstall-nativeview-and-remove-my-data) in the FAQ.
