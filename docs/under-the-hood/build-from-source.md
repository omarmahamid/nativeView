# Build from source

This page shows you how to build, run and test nativeView yourself.

## Requirements

- macOS 14 or later.
- Swift 6. The Xcode Command Line Tools are enough. You do not need Xcode.

To install the Command Line Tools, run `xcode-select --install`.

nativeView has no third-party Swift dependencies.

## Get the code

```sh
git clone https://github.com/omarmahamid/nativeView.git
cd nativeView
```

## Build and run

```sh
swift build                          # debug build
swift run nativeView                 # run the app from the shell
```

## Make an app bundle

```sh
Scripts/bundle.sh                    # release build to build/nativeView.app, ad-hoc signed
open build/nativeView.app
```

`Scripts/bundle.sh` builds the `nativeView` and `nativeview-mcp` products in release mode, copies both into `build/nativeView.app/Contents/MacOS/`, writes the `Info.plist`, and signs the bundle ad hoc. The Claude panel and the terminal setup in Settings both point at the `nativeview-mcp` binary next to the app executable.

## Make the disk image

```sh
Scripts/dmg.sh                       # runs bundle.sh, then writes build/nativeView.dmg
```

The disk image is compressed and holds `nativeView.app` and a link to `/Applications`, with the volume name `nativeView`. The script builds the image under a temporary name, verifies it, and only then replaces `build/nativeView.dmg`, so you can run it as often as you like. A copy of `build/nativeView.app` that is already running keeps using the old build until you restart it.

## Run the checks

```sh
swift run nativeview-check           # offline, deterministic checks (exit 0 on success)
swift run nativeview-check --live    # live Coinbase checks, needs network
```

There is no XCTest target, because XCTest is not part of the Command Line Tools and Swift Testing runs nothing without Xcode. `nativeview-check` is the test suite. It also runs the real `nativeview-mcp` binary against a synthetic host, so it rebuilds that binary first.

## Render screenshots without a window

```sh
swift run nativeView --snapshot DIR  # render fixed scenes offscreen to PNGs in DIR, then exit
```

Snapshot mode needs no network, Keychain or window. It draws every chart scene, the Claude panel scenes and the Add Symbol sheet from seeded synthetic data, in light and dark, at 2x. The chart scenes cover intraday and daily axes, all indicators, the line style, hover, zoom, alerts and a sub-dollar price. The Claude scenes cover a casual chat, tool rows with one expanded, a pending permission, the slash menu, the status line, Markdown replies, and an agent that advertises no controls. Menus are drawn as plain labels, because SwiftUI's `ImageRenderer` cannot draw them. Most screenshots on this site come from this mode.

## Build this documentation

The site uses MkDocs with the Material theme. Python 3.9 or later is enough.

```sh
python3 -m venv .venv
.venv/bin/pip install -r docs/requirements.txt
.venv/bin/mkdocs serve               # preview at http://127.0.0.1:8000
.venv/bin/mkdocs build --strict      # what the publish workflow runs
```

A GitHub Actions workflow, `.github/workflows/docs.yml`, builds the site with `--strict` and publishes it to GitHub Pages on every push to `main` that changes the docs.

## Not built yet

- Binance has no adapter, because its API returned HTTP 451 from the build machine.
- Polygon is planned, not implemented.
- Coinbase and Alpaca return at most 300 bars per request. The chart pages older history 300 bars at a time up to 2,000 bars, and the tools stay at 300.
- There are no drawing tools, no multi-chart layouts and no app icon.
