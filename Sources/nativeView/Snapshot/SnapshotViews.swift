import AgentClient
import MarketCore
import SwiftUI

struct ChartSceneView: View {
    let scene: ChartScene
    let chart: ChartModel

    init(scene: ChartScene) {
        self.scene = scene
        chart = ChartModel.preview(series: scene.series, interval: scene.interval, symbol: nil, viewport: scene.viewport)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(scene.title).font(.title3.weight(.bold))
                Spacer()
                if let last = scene.series.bars.last {
                    Text(Format.price(last.close)).font(.system(size: 26, weight: .semibold).monospacedDigit())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
            Divider().padding(.bottom, 8)
            ChartStack(chart: chart, alerts: scene.alerts, timeZone: scene.timeZone, interactive: false, onAddAlert: nil)
        }
        .frame(width: scene.size.width, height: scene.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

enum SnapshotTranscript {
    static let sample = """
    ## Trend

    BTC lost its **20-bar average** and has not reclaimed it. Momentum is *fading*, but `RSI 14` is not oversold yet.

    - **The drop:** a sharp `-2.4%` leg between 14:00 and 15:30
      - volume was 2x the recent average
      - the lower Bollinger Band was tagged twice
    - **Support:** the prior swing low near 55,100
    - Watch [the daily open](https://example.com/daily) for a reclaim

    ### What I would check

    1. Whether volume dries up on the next bounce
    2. Whether MACD crosses back above its signal line
       - a cross with a shrinking histogram is weaker
    3. The funding rate before sizing anything

    > Free feeds can be delayed or wrong. This is material for discussion, not advice.

    ---

    ```swift
    let stop = low - 1.5 * atr
    let risk = entry - stop
    ```

    Done for now.
    """

    static let streaming = """
    ## Next steps

    - **Entry idea:** wait for a close above the 20-bar average
    - **Risk:** the **stop sits below the swing lo
    """

    static func items() -> [TranscriptItem] {
        var transcript = Transcript()
        transcript.appendUser("Why did BTC drop this afternoon?")
        transcript.apply(.agentMessage(.text(sample)))
        return transcript.items
    }

    static func streamingItems() -> [TranscriptItem] {
        var transcript = Transcript()
        transcript.apply(.agentMessage(.text(streaming)))
        return transcript.items
    }
}

struct TranscriptSceneView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(SnapshotTranscript.items()) { AgentItemView(item: $0) }
            Divider()
            ForEach(SnapshotTranscript.streamingItems()) { AgentItemView(item: $0, isStreaming: true) }
        }
        .padding(14)
        .frame(width: 440, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct AddSymbolSceneView: View {
    var body: some View {
        AddSymbolForm(catalog: SymbolCatalog.entries, isOnWatchlist: { $0.ticker == "BTC-USD" }, onAdd: { _ in }, onDone: {}, entry: "ANT", offscreen: true)
            .background(Color(nsColor: .windowBackgroundColor))
    }
}
