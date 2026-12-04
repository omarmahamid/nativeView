import Foundation
import MarketCore
import Observation

enum ChartPhase: Equatable {
    case loading
    case ready
    case needsCredentials
    case failed(String)
}

@MainActor
@Observable
final class ChartModel {
    private(set) var series = ChartSeries.empty
    private(set) var phase = ChartPhase.loading
    private(set) var symbol: Symbol?
    private(set) var interval = BarInterval.m5
    private(set) var viewport: ChartViewport
    private(set) var isLoadingOlder = false

    @ObservationIgnored private var pendingBars: [Bar]?
    @ObservationIgnored private var source: (feed: any MarketFeed, cache: BarCache?)?
    @ObservationIgnored private var runID = UUID()
    @ObservationIgnored private var exhausted = false
    @ObservationIgnored private var panRemainder = 0.0
    @ObservationIgnored private let defaults: UserDefaults?

    private static let barLimit = HistoryPaging.pageSize
    private static let refreshSeconds = 30.0
    private static let preferencesKey = PreferenceKeys.chartPreferences

    init(defaults: UserDefaults? = .standard) {
        self.defaults = defaults
        let saved = defaults?.data(forKey: Self.preferencesKey).flatMap { try? JSONDecoder().decode(ChartPreferences.self, from: $0) }
        viewport = (saved ?? .standard).applying(to: ChartViewport())
    }

    static func preview(series: ChartSeries, interval: BarInterval, symbol: Symbol?, viewport: ChartViewport) -> ChartModel {
        let model = ChartModel(defaults: nil)
        model.series = series
        model.interval = interval
        model.symbol = symbol
        model.phase = .ready
        model.viewport = viewport
        return model
    }

    func run(symbol: Symbol, interval: BarInterval, feed: any MarketFeed, cache: BarCache?) async {
        runID = UUID()
        self.symbol = symbol
        self.interval = interval
        source = (feed, cache)
        exhausted = false
        isLoadingOlder = false
        series = .empty
        pendingBars = nil
        viewport = ChartPreferences(style: viewport.style, indicators: viewport.indicators).applying(to: ChartViewport())
        phase = .loading
        if let cached = try? await cache?.load(symbol: symbol, interval: interval, limit: Self.barLimit), !cached.isEmpty {
            show(cached)
        }
        while !Task.isCancelled {
            await refresh(symbol: symbol, interval: interval, feed: feed, cache: cache)
            try? await Task.sleep(for: .seconds(Self.refreshSeconds))
        }
    }

    func apply(_ quote: Quote) {
        guard quote.symbol == symbol, !series.bars.isEmpty else { return }
        pendingBars = BarSeries.folding(quote, into: pendingBars ?? series.bars, interval: interval)
    }

    func publishPending() {
        guard let bars = pendingBars else { return }
        pendingBars = nil
        show(bars)
    }

    func pan(bars delta: Double) {
        panRemainder += delta
        let whole = panRemainder.rounded(.towardZero)
        panRemainder -= whole
        guard whole != 0 else { return }
        let next = viewport.panned(bars: whole)
        if next == viewport { panRemainder = 0 }
        update(next)
        loadOlderIfNeeded()
    }

    func zoom(factor: Double, anchor: Double) {
        update(viewport.zoomed(by: factor, anchor: anchor))
        loadOlderIfNeeded()
    }

    func followLatest() {
        update(viewport.followingLatest())
    }

    func hover(_ hover: ChartHover?) {
        update(viewport.hovering(hover))
    }

    func setStyle(_ style: ChartStyle) {
        var next = viewport
        next.style = style
        update(next)
        persist()
    }

    func toggle(_ indicator: Indicator) {
        var next = viewport
        if next.indicators.contains(indicator) {
            next.indicators.remove(indicator)
        } else {
            next.indicators.insert(indicator)
        }
        update(next)
        persist()
    }

    private func update(_ next: ChartViewport) {
        if next != viewport { viewport = next }
    }

    private func persist() {
        let preferences = ChartPreferences(style: viewport.style, indicators: viewport.indicators)
        if let data = try? JSONEncoder().encode(preferences) { defaults?.set(data, forKey: Self.preferencesKey) }
    }

    private func show(_ bars: [Bar]) {
        series = ChartSeries(bars: bars, interval: interval)
        update(viewport.resized(total: bars.count))
    }

    private func refresh(symbol: Symbol, interval: BarInterval, feed: any MarketFeed, cache: BarCache?) async {
        do {
            let fetched = try await feed.bars(ticker: symbol.ticker, interval: interval, limit: Self.barLimit)
            guard !Task.isCancelled else { return }
            try? await cache?.upsert(fetched, symbol: symbol, interval: interval)
            pendingBars = nil
            let merge = HistoryPaging.merge(latest: fetched, into: series.bars)
            series = ChartSeries(bars: merge.bars, interval: interval)
            update(viewport.resized(total: merge.bars.count, shift: -merge.dropped))
            phase = .ready
        } catch FeedError.missingCredentials {
            phase = .needsCredentials
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed((error as? FeedError)?.message ?? error.localizedDescription)
        }
    }

    private func loadOlderIfNeeded() {
        guard viewport.isNearLeftEdge, !isLoadingOlder, !exhausted, series.bars.count < HistoryPaging.cap, source != nil else { return }
        Task { await loadOlder() }
    }

    private func loadOlder() async {
        guard let source, let symbol, let boundary = series.bars.first?.time else { return }
        let token = runID
        let interval = interval
        isLoadingOlder = true
        defer { if token == runID { isLoadingOlder = false } }
        guard let page = try? await HistoryLoader.olderPage(before: boundary, feed: source.feed, symbol: symbol, interval: interval, cache: source.cache),
              token == runID
        else { return }
        let merge = HistoryPaging.prepend(page, to: pendingBars ?? series.bars)
        guard merge.added > 0 else {
            exhausted = true
            return
        }
        pendingBars = nil
        series = ChartSeries(bars: merge.bars, interval: interval)
        update(viewport.prepending(merge.added))
    }
}
