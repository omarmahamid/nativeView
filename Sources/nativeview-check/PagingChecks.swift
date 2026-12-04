import Foundation
import MarketCore

enum PagingChecks {
    static let boundary = ChartFixtures.date("2023-11-15T00:00:00Z")

    static func query(_ url: URL?) throws -> [String: String] {
        let components = try require(url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }, "url")
        return Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    static func history(count: Int) -> [Bar] {
        ChartFixtures.bars(from: "2023-11-01T00:00:00Z", count: count, step: 300)
    }

    static func page(from feed: PagedFeed, before: Date? = nil, limit: Int = 300) async throws -> [Bar] {
        try await feed.bars(ticker: "BTC-USD", interval: .m5, limit: limit, before: before)
    }

    static let all: [Check] = [
        Check(name: "Coinbase candles request without before is unchanged and with before asks for the 300 bars ending just earlier") {
            let plain = CoinbaseRequests.candlesURL(ticker: "BTC-USD", interval: .m5, limit: 300, before: nil)
            try expectEqual(plain?.absoluteString, "https://api.exchange.coinbase.com/products/BTC-USD/candles?granularity=300")
            let paged = try query(CoinbaseRequests.candlesURL(ticker: "BTC-USD", interval: .m5, limit: 300, before: boundary))
            try expectEqual(paged["granularity"], "300")
            try expectEqual(paged["start"], "2023-11-13T23:00:00Z")
            try expectEqual(paged["end"], "2023-11-14T23:59:59Z")
            let short = try query(CoinbaseRequests.candlesURL(ticker: "BTC-USD", interval: .h1, limit: 24, before: boundary))
            try expectEqual(short["start"], "2023-11-14T00:00:00Z")
            let capped = try query(CoinbaseRequests.candlesURL(ticker: "BTC-USD", interval: .m5, limit: 5000, before: boundary))
            try expectEqual(capped["start"], "2023-11-13T23:00:00Z")
            try expect(CoinbaseRequests.candlesURL(ticker: "BTC USD", interval: .m5, limit: 1, before: nil)?.absoluteString.contains("BTC%20USD") == true, "tickers are path-escaped")
        },
        Check(name: "Alpaca bars request without before is unchanged and with before sets end one second earlier") {
            let now = ChartFixtures.date("2023-11-20T12:00:00Z")
            let plain = try query(AlpacaRequests.barsURL(ticker: "AAPL", interval: .m5, limit: 300, now: now))
            try expect(plain["end"] == nil, "no end without before")
            try expectEqual(plain["start"], "2023-10-31T12:00:00Z")
            try expectEqual(plain["timeframe"], "5Min")
            try expectEqual(plain["sort"], "desc")
            let paged = try query(AlpacaRequests.barsURL(ticker: "AAPL", interval: .m5, limit: 300, now: now, before: boundary))
            try expectEqual(paged["end"], "2023-11-14T23:59:59Z")
            try expectEqual(paged["start"], "2023-10-25T23:59:59Z")
            try expectEqual(paged["limit"], "300")
            try expectEqual(paged["feed"], "iex")
            let daily = try query(AlpacaRequests.barsURL(ticker: "AAPL", interval: .d1, limit: 300, now: now, before: boundary))
            try expectEqual(daily["timeframe"], "1Day")
            try expectEqual(daily["end"], "2023-11-14T23:59:59Z")
        },
        Check(name: "Older pages parse for both venues and the loader keeps only bars strictly before the boundary") {
            let coinbase = #"[[1699999980,100.5,102.0,101.0,101.5,12.25],[1699999680,99.0,101.2,100.0,100.5,8.0],[1699999380,98.0,100.0,99.0,99.5,5.5]]"#
            let alpaca = #"{"bars":{"AAPL":[{"c":182.5,"h":183.0,"l":180.1,"n":1,"o":181.0,"t":"2023-11-14T20:55:00Z","v":5000,"vw":181.9},{"c":181.0,"h":182.9,"l":179.6,"n":1,"o":180.0,"t":"2023-11-14T20:50:00Z","v":4000,"vw":180.9}]},"next_page_token":null}"#
            let coinbaseBars = try CoinbaseParser.bars(from: Data(coinbase.utf8))
            let alpacaBars = try AlpacaParser.bars(from: Data(alpaca.utf8), ticker: "AAPL", interval: .m5)
            try expectEqual(coinbaseBars.map(\.time.timeIntervalSince1970), [1699999380, 1699999680, 1699999980])
            try expectEqual(alpacaBars.count, 2)
            try expect(alpacaBars[0].time < alpacaBars[1].time && alpacaBars[1].time < boundary, "ascending and older")
            let feed = PagedFeed(history: coinbaseBars)
            let cutoff = Date(timeIntervalSince1970: 1699999680)
            let older = try await HistoryLoader.olderPage(before: cutoff, feed: feed, symbol: StateChecks.btc, interval: .m5, cache: nil)
            try expectEqual(older.map(\.time.timeIntervalSince1970), [1699999380])
        },
        Check(name: "Paged load through a feed prepends contiguous bars without duplicates until the 2,000 bar cap") {
            let all = history(count: 2_500)
            let feed = PagedFeed(history: all)
            var loaded = try await page(from: feed)
            try expectEqual(loaded.count, 300)
            var pages = 0
            while let first = loaded.first?.time {
                let older = try await HistoryLoader.olderPage(before: first, feed: feed, symbol: StateChecks.btc, interval: .m5, cache: nil)
                let merge = HistoryPaging.prepend(older, to: loaded)
                guard merge.added > 0 else { break }
                loaded = merge.bars
                pages += 1
            }
            try expectEqual(loaded.count, HistoryPaging.cap)
            try expectEqual(pages, 6)
            try expectEqual(loaded, Array(all.suffix(2_000)))
            try expect(zip(loaded, loaded.dropFirst()).allSatisfy { $1.time.timeIntervalSince($0.time) == 300 }, "contiguous and strictly ascending")
            try expectEqual(Set(loaded.map(\.time)).count, loaded.count)
        },
        Check(name: "Paging stops when the feed runs out of history and ignores overlapping pages") {
            let all = history(count: 450)
            let feed = PagedFeed(history: all)
            var loaded = try await page(from: feed)
            let first = try await HistoryLoader.olderPage(before: try require(loaded.first?.time, "first"), feed: feed, symbol: StateChecks.btc, interval: .m5, cache: nil)
            try expectEqual(first.count, 150)
            loaded = HistoryPaging.prepend(first, to: loaded).bars
            try expectEqual(loaded, all)
            let none = try await HistoryLoader.olderPage(before: try require(loaded.first?.time, "first"), feed: feed, symbol: StateChecks.btc, interval: .m5, cache: nil)
            try expectEqual(none.count, 0)
            try expectEqual(HistoryPaging.prepend(none, to: loaded).added, 0)
            let overlapping = HistoryPaging.prepend(Array(all[100..<200]), to: Array(all[150...]))
            try expectEqual(overlapping.added, 50)
            try expectEqual(overlapping.bars, Array(all[100...]))
            let atCap = HistoryPaging.prepend(Array(all[0..<10]), to: Array(all[10..<20]), cap: 10)
            try expectEqual(atCap.added, 0)
        },
        Check(name: "Refreshing the latest bars keeps the older history, applies the cap and reports what was dropped") {
            let all = history(count: 700)
            let loaded = Array(all[0..<600])
            let refreshed = HistoryPaging.merge(latest: Array(all[400..<700]), into: loaded)
            try expectEqual(refreshed.bars, all)
            try expectEqual(refreshed.added, 100)
            try expectEqual(refreshed.dropped, 0)
            let trimmed = HistoryPaging.merge(latest: Array(all[400..<700]), into: loaded, cap: 650)
            try expectEqual(trimmed.bars, Array(all[50..<700]))
            try expectEqual(trimmed.dropped, 50)
            var revised = Array(all[400..<700])
            revised[299] = Bar(time: revised[299].time, open: 1, high: 2, low: 0.5, close: 1.5, volume: 3)
            try expectEqual(HistoryPaging.merge(latest: revised, into: all).bars.last, revised[299])
            try expectEqual(HistoryPaging.merge(latest: [], into: loaded).bars, loaded)
            try expectEqual(HistoryPaging.merge(latest: all, into: []).bars, all)
            let stale = Array(all[0..<100])
            let replaced = HistoryPaging.merge(latest: Array(all[400..<700]), into: stale)
            try expectEqual(replaced.bars, Array(all[400..<700]))
            try expectEqual(replaced.dropped, 100)
            try expectEqual(replaced.added, 300)
        },
        Check(name: "Paged bars are written to the cache and served from it when the feed is offline") {
            let directory = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let cache = try BarCache(directory: directory)
            let all = history(count: 900)
            let online = PagedFeed(history: all)
            let cutoff = all[600].time
            let fetched = try await HistoryLoader.olderPage(before: cutoff, feed: online, symbol: StateChecks.btc, interval: .m5, cache: cache)
            try expectEqual(fetched, Array(all[300..<600]))
            let offline = PagedFeed(history: [], failing: true)
            let cached = try await HistoryLoader.olderPage(before: cutoff, feed: offline, symbol: StateChecks.btc, interval: .m5, cache: cache)
            try expectEqual(cached, fetched)
            let before = try await cache.load(symbol: StateChecks.btc, interval: .m5, limit: 10, before: all[310].time)
            try expectEqual(before, Array(all[300..<310]))
            try await expectThrows(FeedError.transport("offline")) {
                _ = try await HistoryLoader.olderPage(before: cutoff, feed: offline, symbol: StateChecks.btc, interval: .m5, cache: nil)
            }
            let rejecting = RejectingFeed()
            try await expectThrows(FeedError.rejected("no")) {
                _ = try await HistoryLoader.olderPage(before: cutoff, feed: rejecting, symbol: StateChecks.btc, interval: .m5, cache: cache)
            }
        },
        Check(name: "The three argument bars call still means the newest bars") {
            let all = history(count: 100)
            let feed = PagedFeed(history: all)
            let newest = try await feed.bars(ticker: "BTC-USD", interval: .m5, limit: 10)
            try expectEqual(newest, Array(all.suffix(10)))
        },
    ]
}

struct RejectingFeed: MarketFeed {
    let venue = Venue.coinbase

    func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar] {
        throw FeedError.rejected("no")
    }
}
