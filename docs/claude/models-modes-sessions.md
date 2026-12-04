# Models, modes and sessions

The bottom of the Claude panel has small menus for the model, the effort and the permission mode. The top has your conversation history. This page explains each control.

All of these lists come from your own Claude Code. Tickwise has no built-in list of models or modes. A menu appears only when Claude Code offers it, and its choices are the ones your Claude plan and your Claude Code version allow.

## The status line

The line under the message field holds, from left to right:

- **Model**, for example Opus or Sonnet. A larger model is often better at careful analysis and uses more of your plan.
- **Effort**, for example High. Higher effort lets Claude think longer before it answers.
- **Permission mode**, which decides how often Claude asks before it runs a tool. See [Permission modes](#permission-modes).
- **⋯**, a menu with any other options Claude Code offers.
- **Context usage**, for example `48k / 200k (24%)`. It shows how much of Claude's working memory the conversation fills, out of the most it can hold. A cost appears next to it only when Claude Code reports one.
- **Chart** and the wand button. See [Meet Claude in Tickwise](meet-claude.md#show-claude-your-chart).

Tickwise remembers the model, effort and mode you picked last, and applies them to each new session as long as Claude Code still offers them.

## Permission modes

The mode menu decides when Claude Code stops to ask you. The names come from Claude Code and can change between versions. Recent versions offer these:

| Mode | What it does |
|---|---|
| **Manual** | Asks before making changes. |
| **Accept edits** | Accepts file edits on its own and asks about the rest. |
| **Plan** | Makes a plan before it changes anything. |
| **Auto** | Lets Claude make the permission decisions. Offered only on some setups. |
| **Bypass permissions** | Accepts everything without asking. Offered only on some setups. |

!!! warning

    In a mode that does not ask, Claude can switch your chart and create or delete alerts without a prompt. Tickwise tells Claude to change those only when you ask, but a mode that asks first lets you check each change.

## Slash commands

Type `/` at the start of the message field to open the command list. Keep typing to filter it. Use ++arrow-up++ and ++arrow-down++ to move, ++return++ to pick a command, and ++esc++ to close the list.

<figure markdown="span" class="panel">
  ![The slash command list in the Claude panel filtered by "/c", showing compact, context, cost, analyze marked "app", and review](../assets/screenshots/claude-slash-menu-light.png#only-light){ width="460" }
  ![The slash command list in the Claude panel filtered by "/c", showing compact, context, cost, analyze marked "app", and review](../assets/screenshots/claude-slash-menu-dark.png#only-dark){ width="460" }
  <figcaption>The command list. Commands marked "app" belong to Tickwise. The others come from Claude Code. Sample list.</figcaption>
</figure>

- `/analyze` belongs to Tickwise. It sends the chart on screen to Claude with a request for a full read. It is marked **app** in the list.
- Every other command comes from your Claude Code, so the list matches what your version offers.

## Sessions and history

A session is one conversation, and each one lives in its own tab at the top of the panel. Click a tab to switch, click the **+** to start a new conversation in a new tab, and click the **x** on a tab to close it. Your other tabs keep going while you work in one.

Your tabs and conversations survive a restart. When you open Tickwise again, the tabs are where you left them, and the conversation you were in reopens with its full history. A conversation in another tab reopens when you click its tab.

Below the tabs, the panel shows the conversation's title, a status dot, and two controls:

- The clock button lists your earlier sessions. Click one to reopen it with its full history. If it is already open in a tab, you jump to that tab. Otherwise it opens in a new one.
- **Stop** ends the reply Claude is writing, the same as ++esc++.

Start a new tab when you change topic, so Claude does not carry old context into the new question.

Claude Code keeps the history, not Tickwise. The clock button appears only when your Claude Code can list earlier sessions.

## Status dot

| Status | Meaning |
|---|---|
| **Ready** | Waiting for your message. |
| **Working** | Writing a reply or running a tool. |
| **Starting** or **Opening session** | Getting ready. |
| **Sign-in needed** | Claude Code is not signed in. See the [FAQ](../faq.md#the-claude-panel-says-sign-in-or-claude-stopped). |
| **Failed** | Claude stopped. The panel shows the reason and a **Retry** button. |
