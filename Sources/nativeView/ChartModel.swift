import Foundation
import MarketCore
import Observation

enum ChartIndicator: String, CaseIterable, Identifiable {
    case ema20 = "EMA 20"
    case ema50 = "EMA 50"
    case vwap = "VWAP"
    case volume = "Volume"
    case rsi = "RSI 14"

    var id: String { rawValue }
}

enum ChartPhase: Equatable {
    case loading
    case ready
    case needsCredentials
    case failed(String)
}

struct ChartSeries {
    let bars: [Bar]
    let ema20: [Double?]
    let ema50: [Double?]
    let vwap: [Double?]
    let rsi: [Double?]

    static let empty = ChartSeries(bars: [], interval: .m5)

    init(bars: [Bar], interval: BarInterval) {
        let closes = bars.map(\.close)
        self.bars = bars
        ema20 = Indicators.ema(closes, period: 20)
        ema50 = Indicators.ema(closes, period: 50)
        vwap = Indicators.vwap(bars, sessionSeconds: interval == .d1 ? nil : 86400)
        rsi = Indicators.rsi(closes, period: 14)
    }
}

@MainActor
@Observable
final class ChartModel {
    private(set) var series = ChartSeries.empty
    private(set) var phase = ChartPhase.loading
    private(set) var symbol: Symbol?
    private(set) var interval = BarInterval.m5
    var enabled: Set<ChartIndicator> = [.ema20, .volume]

    @ObservationIgnored private var pendingBars: [Bar]?

    private static let barLimit = 300
    private static let refreshSeconds = 30.0

    func run(symbol: Symbol, interval: BarInterval, feed: any MarketFeed, cache: BarCache?) async {
        self.symbol = symbol
        self.interval = interval
        series = .empty
        pendingBars = nil
        phase = .loading
        if let cached = try? await cache?.load(symbol: symbol, interval: interval, limit: Self.barLimit), !cached.isEmpty {
            series = ChartSeries(bars: cached, interval: interval)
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
        series = ChartSeries(bars: bars, interval: interval)
    }

    func toggle(_ indicator: ChartIndicator) {
        if enabled.contains(indicator) {
            enabled.remove(indicator)
        } else {
            enabled.insert(indicator)
        }
    }

    private func refresh(symbol: Symbol, interval: BarInterval, feed: any MarketFeed, cache: BarCache?) async {
        do {
            let fetched = try await feed.bars(ticker: symbol.ticker, interval: interval, limit: Self.barLimit)
            guard !Task.isCancelled else { return }
            try? await cache?.upsert(fetched, symbol: symbol, interval: interval)
            pendingBars = nil
            series = ChartSeries(bars: fetched, interval: interval)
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
}
