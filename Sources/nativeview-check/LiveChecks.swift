import Foundation
import MarketCore
import MarketTools

struct CoinbaseToolHost: MarketToolHost {
    let feed = CoinbaseFeed()

    func bars(for symbol: Symbol, interval: BarInterval, limit: Int) async throws -> [Bar] {
        guard symbol.venue == .coinbase else { throw ToolFailure("only Coinbase is wired in this check") }
        return try await feed.bars(ticker: symbol.ticker, interval: interval, limit: limit)
    }

    func watchlistReport() async throws -> WatchlistReport { throw ToolFailure("unused") }
    func quote(for symbol: Symbol) async throws -> WatchEntry? { throw ToolFailure("unused") }
    func chartState() async throws -> ChartState { throw ToolFailure("unused") }
    func showChart(_ symbol: Symbol, interval: BarInterval?) async throws -> ChartShown { throw ToolFailure("unused") }
    func alertRules() async throws -> [AlertRule] { throw ToolFailure("unused") }
    func createAlert(symbol: Symbol, direction: AlertDirection, price: Double) async throws -> AlertRule { throw ToolFailure("unused") }
    func deleteAlert(id: UUID) async throws -> AlertRule? { throw ToolFailure("unused") }
}

enum LiveChecks {
    static let all: [Check] = [
        Check(name: "live: Coinbase BTC-USD 1m bars are ascending and plentiful") {
            let bars = try await withTimeout(seconds: 20) { try await CoinbaseFeed().bars(ticker: "BTC-USD", interval: .m1, limit: 100) }
            try expect(bars.count >= 50, "got \(bars.count) bars")
            try expect(zip(bars, bars.dropFirst()).allSatisfy { $0.time < $1.time }, "ascending")
            try expect(bars.allSatisfy { $0.low <= $0.high && $0.close > 0 }, "sane OHLC")
        },
        Check(name: "live: Coinbase pages one older block of BTC-USD 5m bars, strictly older and contiguous with the first page") {
            let feed = CoinbaseFeed()
            let first = try await withTimeout(seconds: 20) { try await feed.bars(ticker: "BTC-USD", interval: .m5, limit: 300) }
            let boundary = try require(first.first?.time, "first page")
            let older = try await withTimeout(seconds: 20) { try await HistoryLoader.olderPage(before: boundary, feed: feed, symbol: StateChecks.btc, interval: .m5, cache: nil) }
            try expect(older.count >= 200, "got \(older.count) older bars")
            try expect(older.allSatisfy { $0.time < boundary }, "strictly older than the first page")
            try expect(zip(older, older.dropFirst()).allSatisfy { $1.time.timeIntervalSince($0.time) == 300 }, "ascending with no holes")
            try expectEqual(try require(older.last?.time, "last older bar").addingTimeInterval(300), boundary)
            let merge = HistoryPaging.prepend(older, to: first)
            try expectEqual(merge.bars.count, first.count + older.count)
            try expectEqual(Set(merge.bars.map(\.time)).count, merge.bars.count)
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
        Check(name: "live: get_bars for COINBASE:BTC-USD through dispatcher, socket and client") {
            let path = shortSocketPath()
            let server = ToolSocketServer(path: path, host: CoinbaseToolHost())
            try server.start()
            defer { server.stop() }
            let client = ToolSocketClient(path: path, timeout: 30)
            let bars = await client.call(ToolRequest(tool: "get_bars", arguments: ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 5]))
            guard case .ok(let text) = bars else { throw CheckFailure(description: "get_bars failed: \(bars)") }
            let lines = text.split(separator: "\n").map(String.init)
            try expectEqual(lines.count, 7)
            try expectEqual(lines[0], "symbol: COINBASE:BTC-USD interval: 5m bars: 5 order: oldest first")
            try expectEqual(lines[1], ChartExport.barHeader)
            let rows = lines.dropFirst(2).map { $0.split(separator: ",", omittingEmptySubsequences: false).map(String.init) }
            try expect(rows.allSatisfy { $0.count == 6 && (Double($0[4]) ?? 0) > 0 }, "six numeric cells per row: \(rows)")
            try expect(zip(rows, rows.dropFirst()).allSatisfy { $0[0] < $1[0] }, "ascending timestamps")
            let indicators = await client.call(ToolRequest(tool: "get_indicators", arguments: ["symbol": "COINBASE:BTC-USD", "interval": "1h"]))
            guard case .ok(let summary) = indicators else { throw CheckFailure(description: "get_indicators failed: \(indicators)") }
            try expect(summary.contains("bars_loaded:") && !summary.contains("ema50: unavailable"), summary)
            let invalid = await client.call(ToolRequest(tool: "get_bars", arguments: ["symbol": "COINBASE:NOT-A-REAL-PAIR", "interval": "5m"]))
            try expect(invalid.isError, "an unknown product is an error, got \(invalid)")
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
