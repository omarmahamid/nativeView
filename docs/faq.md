# FAQ and troubleshooting

## Tickwise will not open the first time

macOS blocks the first launch because Tickwise is not signed with an Apple developer certificate and not notarized. This is expected. Allow it once:

- **macOS 15 and later.** Try to open the app and click **Done**. Then go to **System Settings** > **Privacy & Security**, scroll to **Security**, click **Open Anyway**, and confirm.
- **macOS 14.** Right-click **Tickwise** in Applications, choose **Open**, then click **Open**.

The full steps are in [Install Tickwise](get-started/install.md#open-it-the-first-time). You repeat this once for each new version.

??? info "If you are comfortable with Terminal"

    The block comes from a quarantine flag that macOS sets on downloaded files. You can remove it from the installed app instead:

    ```sh
    xattr -dr com.apple.quarantine /Applications/Tickwise.app
    ```

    Only do this for a copy you downloaded from the project's own release page.

## Does it run on an Intel Mac, Windows or iPhone?

No. Tickwise needs a Mac with Apple Silicon and macOS 14 or later.

## US stocks say "Add key" or "Needs key"

Tickwise has no Alpaca key yet. Get a free key and enter it in **Settings**. See [Add US stocks](get-started/us-stocks.md).

## US stocks stay on "Connecting" or show "Offline"

Hold the pointer over the status next to **US Equities · Alpaca IEX** to read the reason.

- **Rejected** usually means the key ID or secret is wrong. Open **Settings**, click **Clear**, and enter the key again. Copy the secret with no extra spaces.
- Alpaca limits how many live connections one account can have at a time. If another app or another Mac streams market data with the same key, close it or create a separate key for Tickwise.
- If your internet connection dropped, Tickwise reconnects on its own when it comes back.

Crypto and US stocks use separate feeds, so one can be live while the other is not.

## macOS asks for Keychain access after an update

If you saved an Alpaca key, each new version of Tickwise asks once whether it may use the key in your Keychain. Enter your Mac password and click **Always Allow**.

This happens because Tickwise is not signed with a developer certificate. macOS cannot tell that the new version comes from the same developer as the old one, so it asks again.

If you click **Deny**, Tickwise cannot read the key and US stocks stop loading. Quit and reopen Tickwise to see the prompt again, or enter the key again in Settings.

## My prices differ from my broker's

Tickwise uses free feeds from one venue each. Crypto comes from Coinbase. US stocks come from IEX, one exchange among many. Your broker combines trades from every venue, so its prices and volume can differ slightly. Volume in Tickwise is much lower for US stocks for the same reason.

## An alert did not fire

- Tickwise was closed. Alerts work only while the app is open. Closing the window quits the app, so minimize it with ++cmd+m++ instead.
- The alert had already fired. Each alert fires once and then shows **Fired**.
- You removed the symbol from the watchlist, which deleted its alerts.
- The feed for that symbol was not live, for example a US stock without an Alpaca key.
- You saw no Mac notification because notifications for Tickwise are off. Check **System Settings** > **Notifications** > **Tickwise**.

## The Claude panel says Sign in or Claude stopped

**Sign in to Claude.** Claude Code on your Mac is not logged in. Open Terminal, run `claude /login`, finish the sign-in, then click **Retry** in the panel.

**Claude stopped.** Click **Agent output** in the panel to read what went wrong. Common causes:

- Node.js is not installed, or your Terminal cannot find it. Install it from [nodejs.org](https://nodejs.org/en/download) and click **Retry**.
- Claude Code is not installed. Follow [Anthropic's setup guide](https://code.claude.com/docs/en/setup).
- There was no internet connection on the first start, so the helper could not download. Connect and click **Retry**.
- The start command in **Settings** > **Agent** was changed. Click **Reset** to go back to the default.

The first start can take a minute while the helper downloads. That is normal.

## There is no model menu, or a control is missing

The model, effort and mode menus, the slash commands and the session history all come from your Claude Code. Tickwise shows a control only when Claude Code offers it. If one is missing, update Claude Code and start a new session. The chat itself works without any of them.

## The Claude session history is empty after I updated

Your watchlist, alerts, saved candles and settings carried over, but the Claude panel works from a new folder, so its session history starts empty. Claude Code still has your earlier conversations.

## Can Claude trade for me?

No. Tickwise has no connection to a broker and cannot place orders. Claude can read data, switch your chart and manage your alerts, nothing more inside Tickwise.

## How much does Claude cost?

Claude runs on your own Claude subscription or API account. Tickwise adds no charge. See [Know what it costs](claude/good-habits.md#know-what-it-costs).

## Where is my data?

Your watchlist, alerts and saved candles are in `~/Library/Application Support/Tickwise/`. Your Alpaca key is in your macOS Keychain. Nothing is stored online. See [Your data and privacy](privacy.md).

## How do I uninstall Tickwise and remove my data?

1. If you saved an Alpaca key, open **Settings** and click **Clear**. This removes the key from your Keychain.
2. Quit Tickwise.
3. Drag **Tickwise** from Applications to the Trash.
4. In Finder, choose **Go** > **Go to Folder**, enter `~/Library/Application Support/`, and move the **Tickwise** folder to the Trash.
5. In the same way, go to `~/Library/Preferences/` and move `com.tickwise.app.plist` to the Trash. It holds your chart and Claude panel choices.
6. If you added the tools to Claude Code in Terminal, run `claude mcp remove tickwise`.

Your Claude conversations are kept by Claude Code itself, not by Tickwise. Manage them in Claude Code.
