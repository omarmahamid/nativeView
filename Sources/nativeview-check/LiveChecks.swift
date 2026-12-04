import Foundation
import MarketCore

enum LiveChecks {
    static let all: [Check] = [
        Check(name: "live: Coinbase BTC-USD 1m bars are ascending and plentiful") {
            let bars = try await withTimeout(seconds: 20) { try await CoinbaseFeed().bars(ticker: "BTC-USD", interval: .m1, limit: 100) }
            try expect(bars.count >= 50, "got \(bars.count) bars")
            try expect(zip(bars, bars.dropFirst()).allSatisfy { $0.time < $1.time }, "ascending")
            try expect(bars.allSatisfy { $0.low <= $0.high && $0.close > 0 }, "sane OHLC")
        },
        Check(name: "live: Coinbase serves bars for all five intervals") {
            for interval in BarInterval.allCases {
                let bars = try await withTimeout(seconds: 20) { try await CoinbaseFeed().bars(ticker: "BTC-USD", interval: interval, limit: 20) }
                try expect(!bars.isEmpty, "\(interval.rawValue) empty")
            }
        },
        Check(name: "live: at least 3 BTC-USD quotes within 30s") {
            let count = try await withTimeout(seconds: 30) {
                var received = 0
                for try await quote in CoinbaseFeed().quotes(for: ["BTC-USD"]) {
                    guard quote.price > 0, quote.symbol.ticker == "BTC-USD" else { throw CheckFailure(description: "bad quote \(quote)") }
                    received += 1
                    if received == 3 { break }
                }
                return received
            }
            try expectEqual(count, 3)
        },
        Check(name: "live: FeedRouter and QuoteStore reach .live with a price") {
            let store = await QuoteStore()
            let router = FeedRouter(feeds: [CoinbaseFeed()], sink: store)
            let btc = Symbol(venue: .coinbase, ticker: "BTC-USD")
            await router.follow([btc])
            let reached = await waitUntil(seconds: 30) { await reachedLive(store, btc) }
            await router.stop()
            let finalStatus = await store.status(for: .coinbase)
            try expect(reached, "status was \(finalStatus)")
        },
        Check(name: "live: AlpacaFeed without credentials yields missingCredentials") {
            let feed = AlpacaFeed(credentials: { nil })
            try await expectThrows(FeedError.missingCredentials) {
                for try await _ in feed.quotes(for: ["AAPL"]) {}
            }
            try await expectThrows(FeedError.missingCredentials) {
                _ = try await feed.bars(ticker: "AAPL", interval: .d1, limit: 5)
            }
        },
    ]
}
