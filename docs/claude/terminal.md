# Use nativeView from the terminal

If you already use Claude Code in Terminal, you can give it the same nine nativeView tools the Claude panel has. Then you can ask about your watchlist, fetch candles or set alerts from any Claude Code session, while nativeView runs.

This works through MCP, the standard way Claude Code connects to outside tools. You set it up once with one command.

## Set it up

1. Open nativeView and go to **Settings** (++cmd+comma++).
2. In the **Agent** section, find **Terminal Claude Code**. It shows a command that starts with `claude mcp add nativeview`.
3. Click **Copy** next to it.
4. Paste the command into Terminal and press ++return++.

The command points Claude Code at a small program inside the nativeView app. If you move nativeView to another folder, run the new command from Settings again.

!!! info "Use it in every folder"

    Claude Code adds the tools only for the folder you run the command in. To have them in every folder, add `--scope user` after `add`. With nativeView in your Applications folder, the command is:

    ```sh
    claude mcp add --scope user nativeview -- "/Applications/nativeView.app/Contents/MacOS/nativeview-mcp"
    ```

## Use it

Start Claude Code as you normally do and ask a question that needs market data:

- "What is on my nativeView watchlist?"
- "Get the last 120 hourly candles of ETH-USD from nativeView and describe the trend."
- "Set a nativeView alert for AAPL below 180."

Claude Code asks your permission before it uses a nativeView tool, the same as with any other tool. In Claude Code, `/mcp` shows whether nativeView is connected.

## nativeView must be running

The tools read from the open app. The app holds your prices, your Alpaca key and your alerts, and the terminal tools ask it for each answer. If nativeView is closed, every tool answers:

> nativeView is not running. Open the app and try again.

Open nativeView and ask again. You do not need to restart Claude Code.

## Remove it

To remove the tools from Claude Code, run:

```sh
claude mcp remove nativeview
```

If you added them with `--scope user`, add the same option to this command.

The Claude panel inside nativeView does not need this setup. It gets the tools on its own every time it starts.
