import Foundation
import MarketCore

final class StreamGauge: @unchecked Sendable {
    private let lock = NSLock()
    private var active = 0
    private var started = 0

    var activeStreams: Int { lock.withLock { active } }
    var startedStreams: Int { lock.withLock { started } }

    func opened() { lock.withLock { active += 1; started += 1 } }
    func closed() { lock.withLock { active -= 1 } }
}

struct GaugedFeed: MarketFeed {
    let venue: Venue
    let gauge: StreamGauge
    let failure: FeedError?

    func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error> {
        gauge.opened()
        let gauge = gauge
        let venue = venue
        let failure = failure
        return AsyncThrowingStream { continuation in
            if let failure {
                continuation.finish(throwing: failure)
            } else {
                for ticker in tickers {
                    continuation.yield(Quote(symbol: Symbol(venue: venue, ticker: ticker), price: 1, time: Date()))
                }
            }
            continuation.onTermination = { _ in gauge.closed() }
        }
    }

    func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar] { [] }
}

actor StatusLog: RouterSink {
    private(set) var statuses: [Venue: FeedStatus] = [:]
    private(set) var quotes = 0

    func receive(_ quote: Quote) { quotes += 1 }
    func receive(status: FeedStatus, for venue: Venue) { statuses[venue] = status }
    func status(_ venue: Venue) -> FeedStatus? { statuses[venue] }
}

enum RouterChecks {
    static let all: [Check] = [
        Check(name: "FeedRouter keeps exactly one stream per venue as the symbol set changes") {
            let gauge = StreamGauge()
            let store = await QuoteStore()
            let router = FeedRouter(feeds: [GaugedFeed(venue: .coinbase, gauge: gauge, failure: nil)], sink: store)
            await router.follow([Symbol(venue: .coinbase, ticker: "BTC-USD")])
            try expect(await waitUntil(seconds: 2) { await store.quote(for: Symbol(venue: .coinbase, ticker: "BTC-USD")) != nil }, "first quote reaches the store")
            for index in 0..<25 {
                await router.follow([Symbol(venue: .coinbase, ticker: "BTC-USD"), Symbol(venue: .coinbase, ticker: "T\(index)-USD")])
            }
            try expect(await waitUntil(seconds: 2) { gauge.activeStreams == 1 }, "old streams closed, active=\(gauge.activeStreams)")
            await router.follow([])
            try expect(await waitUntil(seconds: 2) { gauge.activeStreams == 0 }, "all streams closed, active=\(gauge.activeStreams)")
            try expectEqual(await store.status(for: .coinbase), .idle)
            await router.stop()
        },
        Check(name: "FeedRouter does not restart a stream when the set is unchanged") {
            let gauge = StreamGauge()
            let router = FeedRouter(feeds: [GaugedFeed(venue: .coinbase, gauge: gauge, failure: nil)], sink: StatusLog())
            let symbols: Set<Symbol> = [Symbol(venue: .coinbase, ticker: "BTC-USD")]
            await router.follow(symbols)
            await router.follow(symbols)
            await router.follow(symbols)
            try expect(await waitUntil(seconds: 2) { gauge.startedStreams >= 1 }, "stream started")
            try await Task.sleep(for: .milliseconds(100))
            try expectEqual(gauge.startedStreams, 1)
            await router.stop()
        },
        Check(name: "FeedRouter reports live and delivers quotes to the QuoteStore") {
            let store = await QuoteStore()
            let router = FeedRouter(feeds: [GaugedFeed(venue: .coinbase, gauge: StreamGauge(), failure: nil)], sink: store)
            await router.follow([Symbol(venue: .coinbase, ticker: "BTC-USD")])
            try expect(await waitUntil(seconds: 2) { await store.status(for: .coinbase) == .live }, "status live")
            await router.stop()
        },
        Check(name: "FeedRouter retries failures with backoff and reports failed") {
            let gauge = StreamGauge()
            let log = StatusLog()
            let feed = GaugedFeed(venue: .coinbase, gauge: gauge, failure: .transport("boom"))
            let router = FeedRouter(feeds: [feed], sink: log, backoff: Backoff(base: 0.01, cap: 0.04))
            await router.follow([Symbol(venue: .coinbase, ticker: "BTC-USD")])
            try expect(await waitUntil(seconds: 3) { gauge.startedStreams >= 4 }, "retried, started=\(gauge.startedStreams)")
            try expect(await waitUntil(seconds: 1) { await log.status(.coinbase) == .failed("boom") }, "failed status")
            await router.stop()
            try expect(await waitUntil(seconds: 1) { await log.status(.coinbase) == .idle }, "idle after stop")
        },
        Check(name: "FeedRouter marks a venue needsCredentials when the feed has none") {
            let log = StatusLog()
            let router = FeedRouter(feeds: [AlpacaFeed(credentials: { nil })], sink: log, backoff: Backoff(base: 0.01, cap: 0.01))
            await router.follow([Symbol(venue: .usEquity, ticker: "AAPL")])
            try expect(await waitUntil(seconds: 2) { await log.status(.usEquity) == .needsCredentials }, "needsCredentials")
            await router.stop()
        },
        Check(name: "AlpacaFeed without credentials throws missingCredentials for quotes and bars") {
            let feed = AlpacaFeed(credentials: { nil })
            try await expectThrows(FeedError.missingCredentials) {
                for try await _ in feed.quotes(for: ["AAPL"]) {}
            }
            try await expectThrows(FeedError.missingCredentials) {
                _ = try await feed.bars(ticker: "AAPL", interval: .m1, limit: 10)
            }
        },
    ]
}
