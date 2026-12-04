# Prompt ideas

These are questions you can type into the Claude panel as they are, or change to fit your symbols. Each group says what Claude does behind the scenes, so you know what to expect.

!!! note "Not investment advice"

    Claude's answers are for discussion. Check the numbers on your own chart before you act on anything.

## Read this chart

Switch on **Chart** before you send these, or click the wand button for a full read. See [Show Claude your chart](meet-claude.md#show-claude-your-chart).

- "Analyze this chart. Where are support and resistance?"
- "Is this trend still intact, or is it rolling over?"
- "What happened in the last ten candles? Anything unusual?"
- "Where would a pullback likely find buyers on this chart, and why?"
- "Summarize this chart in three lines for my trading journal."

Claude reads the attached candles and indicator values. It may also open the full chart file for older candles.

## Scan the watchlist

- "How is my watchlist doing? Sort it from strongest to weakest."
- "Which coins on my watchlist are above their 50 EMA on the hourly?"
- "Which of my stocks has the highest RSI on the daily?"
- "Is any symbol on my watchlist near its high of the last 300 hourly candles?"

Claude lists your watchlist with `get_watchlist`, then checks each symbol with `get_indicators` or `get_bars`. A scan of many symbols takes several steps, so it takes longer and uses more of your Claude plan.

## Compare symbols

- "Compare ETH and SOL on the hourly chart. Which one is stronger?"
- "How did AAPL do against SPY over the last two weeks?"
- "Is NVDA moving with QQQ today, or on its own?"

!!! tip

    nativeView has the intervals 1m, 5m, 15m, 1h and 1d. If you ask for another one, such as 4 hours, Claude has to build it from hourly candles. Say "hourly" or "daily" for the fastest answer.

Claude fetches candles for each symbol with `get_bars`. The symbols do not have to be on your watchlist.

## Explain an indicator

- "What is RSI saying on this chart, and how much weight would you give it?"
- "Explain the MACD histogram like I am new to it, using this chart."
- "Why is the price outside the Bollinger Bands, and what usually happens next?"
- "What is VWAP and why do day traders watch it?"

Questions about how an indicator works need no data. Claude answers them right away. With **Chart** on, it explains them with your chart's numbers.

## Set alerts

- "Set an alert if BTC goes above 70,000."
- "Put an alert just under today's low on TSLA."
- "Set alerts 3% above and below the current ETH price."
- "Which alerts do I have? Delete the ones that already fired."

Claude creates alerts with `create_alert` and removes them with `delete_alert`. It asks before it does, unless your permission mode says otherwise. Alerts fire only while nativeView is open. See [Alerts](../charts/alerts.md).

## Change the chart

- "Show me SOL on the 15 minute chart."
- "Put AMD on screen. Add it to my watchlist if it is not there."

Claude uses `show_chart`. The chart switches in front of you.

## Go deeper with numbers

- "Get 300 hourly candles of BTC and tell me the average range of a candle."
- "On the daily chart, how many of the last 100 days closed above EMA 20?"
- "What was the largest single 5 minute drop in ETH in the last 300 candles?"
- "Find the days in the last 300 where AAPL gapped up more than 1%."

Claude fetches candles with `get_bars`, often with the indicator values included, and works out the answer. For a long calculation it may run a short script on your Mac with Claude Code's own tools. It asks you first, unless your permission mode says otherwise.

## Tips for better answers

- Name the symbol and the interval. "BTC on the hourly" gets a better answer than "bitcoin".
- Ask for numbers. "Cite prices" or "give me the levels" keeps the answer concrete.
- Ask Claude to check itself. "Fetch the data again and confirm that level" works well.
- Start a **New Session** when you change topic, so old context does not leak into the new question.
