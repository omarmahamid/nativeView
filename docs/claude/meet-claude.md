# Meet Claude in nativeView

nativeView has a Claude panel next to the chart. You chat with Claude about markets, and Claude can look up prices, candles and indicators in the app while it answers. This page covers what you need, how to start it, and how to show Claude your chart.

!!! note "Not investment advice"

    Claude is a discussion partner. It can be wrong, and the free data feeds can be delayed or incomplete. Nothing Claude says in nativeView is investment advice.

## What it is

The panel runs Claude Code, Anthropic's agent tool, on your own Mac with your own Claude login. nativeView does not have its own Claude account and does not see your login. It starts your Claude Code, shows the conversation, and gives Claude a set of tools to read data from the app. See [What Claude can do](what-claude-can-do.md) for the full list.

<figure markdown="span" class="panel">
  ![The Claude panel with the message "whats up ?" and a short friendly reply asking what you want to look at](../assets/screenshots/claude-chat-light.png#only-light){ width="460" }
  ![The Claude panel with the message "whats up ?" and a short friendly reply asking what you want to look at](../assets/screenshots/claude-chat-dark.png#only-dark){ width="460" }
  <figcaption>Small talk gets a short answer, not an unrequested analysis. Sample conversation.</figcaption>
</figure>

## What you need

- **Claude Code**, installed and signed in. If you can type `claude` in Terminal and get a session, you are ready. To install it, follow [Anthropic's Claude Code setup guide](https://code.claude.com/docs/en/setup).
- **Node.js**, from [nodejs.org](https://nodejs.org/en/download). nativeView uses it to run the small helper that connects the panel to Claude Code.
- **A Claude subscription or an Anthropic API account.** Every message uses your own plan. nativeView adds no charge of its own.

You do not need any of this for charts and alerts. The rest of nativeView works without Claude.

## Start Claude

1. Click the sparkles button in the top right corner of the window. The Claude panel opens on the right.
2. Click **Start Claude**.
3. Wait for the status under the title to change from **Starting** to **Ready**. The first start can take a minute, because nativeView downloads a small helper.

If you chatted before, the panel also offers **Resume last session**, which reopens your previous conversation.

If the panel says **Sign in to Claude**, open Terminal, run `claude /login`, then click **Retry**. For other problems, see the [FAQ](../faq.md#the-claude-panel-says-sign-in-or-claude-stopped).

## Chat freely

Type in the field at the bottom of the panel and press ++return++. You can ask about anything: a market move, how an indicator works, what to watch this week.

| Key | What it does |
|---|---|
| ++return++ | Send the message. |
| ++shift+return++ | Start a new line. |
| ++arrow-up++ in an empty field | Bring back your previous message. |
| ++esc++ | Stop the reply Claude is writing. |
| `/` at the start | Open the list of commands. See [Models, modes and sessions](models-modes-sessions.md). |

You can keep typing while Claude works. Press ++return++ and your message waits in line, then goes out when Claude finishes.

Your message carries only what you type. Claude does not see your screen. When a question needs data, Claude fetches it with its tools, and each step shows as a line in the conversation.

## Show Claude your chart

To ask about the chart on screen, attach it to your message.

1. Click **Chart**, with the paperclip, at the bottom right of the panel. It turns blue.
2. Type your question and press ++return++.

<figure markdown="span" class="panel">
  ![The bottom of the Claude panel with the question "Compare AAPL with SPY" typed and the Chart button switched on](../assets/screenshots/claude-attach-chart-light.png#only-light){ width="460" }
  ![The bottom of the Claude panel with the question "Compare AAPL with SPY" typed and the Chart button switched on](../assets/screenshots/claude-attach-chart-dark.png#only-dark){ width="460" }
  <figcaption>With Chart switched on, the chart on screen goes with your next message.</figcaption>
</figure>

The attachment holds the symbol, the interval, the latest close and indicator values, the change shown in the chart header, and the last 30 candles. Claude can also open a file with every candle loaded on your chart. Your message shows a small tag such as "AAPL · 5m · 156 bars" so you can see what went along.

**Chart** switches itself off after one message. Switch it on again for the next question about the chart.

## Analyze this chart

For a full read of the chart in one click, click the wand button next to **Chart**, or type `/analyze`. nativeView sends a fixed request with the chart attached. It asks Claude for:

- the trend and momentum,
- the key support and resistance levels,
- what EMA 20, EMA 50, VWAP and RSI say,
- anything unusual in the recent candles,

with concrete prices, and no investment advice.

A typical answer opens with a one-line verdict, then short points on trend, momentum, resistance, support and the last candle, and ends with a reminder that it is not advice.

<figure markdown="span" class="panel">
  ![A formatted Claude reply with a Trend heading, bullet points about the drop and support, a numbered list of things to check, and a note that the material is for discussion, not advice](../assets/screenshots/claude-reply-light.png#only-light){ width="460" }
  ![A formatted Claude reply with a Trend heading, bullet points about the drop and support, a numbered list of things to check, and a note that the material is for discussion, not advice](../assets/screenshots/claude-reply-dark.png#only-dark){ width="460" }
  <figcaption>Replies use headings, lists and bold text. This sample reply is drawn from fixed text, not a live market.</figcaption>
</figure>

## Next steps

- See every action Claude can take in [What Claude can do](what-claude-can-do.md).
- Borrow a question from [Prompt ideas](prompt-ideas.md).
