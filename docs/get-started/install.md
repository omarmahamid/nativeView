# Install nativeView

This page takes you from download to an open app with live crypto prices. It takes a few minutes, most of it on one macOS security step.

## Check your Mac

You need:

- A Mac with Apple Silicon (M1 or later). Intel Macs are not supported.
- macOS 14 Sonoma or later.
- An internet connection for live prices.

nativeView runs only on the Mac for now. There is no Windows, Linux or iPhone version.

## Download and copy the app

1. Download the app.

    [Download for Mac](https://github.com/omarmahamid/nativeView/releases/latest/download/nativeView.dmg){ .md-button .md-button--primary }

2. Open `nativeView.dmg` from your Downloads folder. A window opens with the nativeView app and a shortcut to your Applications folder.
3. Drag **nativeView** onto **Applications**.
4. Eject the disk image. You can delete the `.dmg` file afterwards.

## Open it the first time

!!! warning "macOS will block the first launch"

    nativeView is not signed with an Apple developer certificate and is not notarized by Apple. macOS therefore refuses to open it the first time and says it cannot check the app for malicious software. You allow it once, and after that it opens like any other app.

Follow the steps for your macOS version. To see your version, open the Apple menu and choose **About This Mac**.

=== "macOS 15 Sequoia and later"

    1. Open your Applications folder and double-click **nativeView**. macOS shows a warning. Click **Done**.
    2. Open **System Settings** and go to **Privacy & Security**.
    3. Scroll down to the **Security** section. You see a line that says nativeView was blocked.
    4. Click **Open Anyway**.
    5. In the dialog that follows, click **Open Anyway** again and confirm with your password or Touch ID.

=== "macOS 14 Sonoma"

    1. Open your Applications folder.
    2. Right-click **nativeView** (or hold ++ctrl++ and click it) and choose **Open**.
    3. In the dialog, click **Open**.

    If the dialog has no **Open** button, use the **Open Anyway** button in **System Settings** > **Privacy & Security** instead.

You do this once per installed version.

## Allow notifications

On its first launch, nativeView asks for permission to send notifications. Click **Allow** if you want your price alerts to show up as Mac notifications. You can change this later in **System Settings** > **Notifications** > **nativeView**.

## What you see

The window opens with a watchlist on the left and a chart on the right. Bitcoin, Ethereum and Solana go live within a few seconds, with no account or key.

Apple, Tesla and NVIDIA are on the watchlist too, but they show **Add key** until you add a free Alpaca key. See [Add US stocks](us-stocks.md).

## Update to a new version

1. Quit nativeView.
2. Download the new `nativeView.dmg` and drag the app onto **Applications**. Choose **Replace** when asked.
3. Allow the first launch again, as described in [Open it the first time](#open-it-the-first-time).

Your watchlist, alerts and price history stay where they are.

If you saved an Alpaca key, macOS asks whether nativeView may use it from your Keychain the first time each new version starts. Enter your Mac password and click **Always Allow**. This happens because each version is a new, unsigned build, so macOS cannot tell that it comes from the same developer.

## Next step

[Open your first chart](first-chart.md){ .md-button .md-button--primary }
