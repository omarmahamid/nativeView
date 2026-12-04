# Good habits and limits

Claude is useful when you know what it sees, what it costs and where it can go wrong. This page collects those limits in one place.

## Claude is a discussion partner, not an adviser

Claude can read a chart, explain an indicator and check a level faster than you can scroll. It does not know where the market goes next, and it can be confidently wrong. nativeView tells Claude that its analysis is discussion and not investment advice, and good answers end with that reminder.

Use Claude to test your own thinking. Ask it for the case against your idea, not only the case for it.

!!! note "Not investment advice"

    Nothing Claude says in nativeView is investment advice. You make your own decisions and carry their risk.

## Check the data

nativeView uses free data feeds, and each one covers a single venue.

- Crypto prices come from Coinbase only.
- US stock prices come from IEX through Alpaca only, a small share of all US trading.
- Free feeds can be delayed, partial or wrong. Prices can differ slightly from your broker's.

When a number matters, look at it on the chart yourself, or ask Claude to fetch it again. Claude sees the same data you see, with the same gaps.

## Know what Claude sees

- **What you type.** Your message carries only your own words.
- **The chart, when you attach it.** Only for the one message where **Chart** is on, or when you use **Analyze this chart**.
- **Tool results.** Whatever Claude fetches from nativeView while it answers. Each fetch shows as a line in the conversation.
- **A working folder.** nativeView keeps a folder for Claude with your watchlist prices and the chart on screen. It refreshes the folder each time you send a message. Claude reads it only when it needs to.

Claude does not see your screen, your Alpaca key, or anything else on your Mac unless it runs one of Claude Code's own tools to look, and those follow your permission mode.

## Know what it costs

Every message uses your own Claude plan. nativeView adds no charge and does not see your bill.

- On a subscription, long conversations and big scans use more of your usage limit.
- On an API account, you pay for what you use. The status line shows a cost when Claude Code reports one.

To use less, start a **New Session** for each new topic, ask about a few symbols at a time, and pick a smaller model for quick questions.

## Pick a permission mode you are comfortable with

Claude can change your chart and your alerts, and Claude Code can run commands on your Mac. The permission mode decides when it asks you first.

- A mode that asks before it acts is the safe default. You see each step and approve it.
- A mode that does not ask is faster, but Claude can then switch charts and create or delete alerts without a prompt.
- Read each permission request before you click **Yes**. It names the tool and what it is about to do.

See [Permission modes](models-modes-sessions.md#permission-modes).

## Remember the app limits

- Alerts that Claude sets fire only while nativeView is open.
- Claude can fetch up to 300 candles per request, and only for the intervals 1m, 5m, 15m, 1h and 1d.
- Claude cannot place orders. nativeView has no connection to a broker.
