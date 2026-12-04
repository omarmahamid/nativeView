import Foundation
import MarketCore

enum ParserChecks {
    static let coinbaseTicker = """
    {"type":"ticker","sequence":37475248783,"product_id":"ETH-USD","price":"1285.22","open_24h":"1310.79","volume_24h":"245532.79","low_24h":"1280.52","high_24h":"1313.8","best_bid":"1285.04","best_ask":"1285.27","side":"buy","time":"2022-10-19T23:28:22.061769Z","trade_id":20153558,"last_size":"0.03"}
    """

    static let coinbaseCandles = """
    [[1699999980,100.5,102.0,101.0,101.5,12.25],[1699999920,99.0,101.2,100.0,100.5,8.0],[1699999860,98.0,100.0,99.0,99.5,5.5]]
    """

    static let alpacaBars = """
    {"bars":{"AAPL":[{"c":182.5,"h":183.0,"l":180.1,"n":1000,"o":181.0,"t":"2022-01-04T05:00:00Z","v":5000,"vw":181.9},{"c":181.0,"h":182.9,"l":179.6,"n":900,"o":180.0,"t":"2022-01-03T05:00:00Z","v":4000,"vw":180.9}]},"next_page_token":null}
    """

    static let alpacaSnapshots = """
    {"AAPL":{"latestTrade":{"c":["@"],"i":1,"p":190.25,"s":100,"t":"2024-05-01T15:30:00.123456789Z","x":"V","z":"C"},"prevDailyBar":{"c":188.0,"h":191,"l":187,"n":1,"o":189,"t":"2024-04-30T04:00:00Z","v":10,"vw":189}},"NOPE":{}}
    """

    static let all: [Check] = [
        Check(name: "Coinbase ticker parses into a Quote with open_24h reference") {
            guard case .quote(let quote) = try CoinbaseParser.message(from: Data(coinbaseTicker.utf8)) else {
                throw CheckFailure(description: "not a quote")
            }
            try expectEqual(quote.symbol, Symbol(venue: .coinbase, ticker: "ETH-USD"))
            try expectClose(quote.price, 1285.22)
            try expectClose(quote.reference, 1310.79)
            try expectClose(quote.time.timeIntervalSince1970, 1666222102.061, tolerance: 0.01)
            try expectClose(quote.changeFraction, (1285.22 - 1310.79) / 1310.79, tolerance: 1e-9)
        },
        Check(name: "Coinbase control messages map to subscribed, failure, ignored") {
            try expectEqual(try CoinbaseParser.message(from: Data(#"{"type":"subscriptions","channels":[]}"#.utf8)), .subscribed)
            try expectEqual(try CoinbaseParser.message(from: Data(#"{"type":"error","message":"bad","reason":"nope"}"#.utf8)), .failure("nope"))
            try expectEqual(try CoinbaseParser.message(from: Data(#"{"type":"heartbeat"}"#.utf8)), .ignored)
        },
        Check(name: "Coinbase garbage throws malformed") {
            try await expectThrows(FeedError.malformed("coinbase message")) {
                _ = try CoinbaseParser.message(from: Data("not json".utf8))
            }
        },
        Check(name: "Coinbase subscribe message lists tickers on the ticker channel") {
            try expectEqual(
                CoinbaseParser.subscribeMessage(tickers: ["ETH-USD", "BTC-USD"]),
                #"{"type":"subscribe","product_ids":["BTC-USD","ETH-USD"],"channels":["ticker"]}"#
            )
        },
        Check(name: "Coinbase candles map [time,low,high,open,close,volume] and sort ascending") {
            let bars = try CoinbaseParser.bars(from: Data(coinbaseCandles.utf8))
            try expectEqual(bars.count, 3)
            try expect(bars[0].time < bars[1].time && bars[1].time < bars[2].time, "ascending")
            try expectEqual(bars[2], Bar(time: Date(timeIntervalSince1970: 1699999980), open: 101, high: 102, low: 100.5, close: 101.5, volume: 12.25))
        },
        Check(name: "Coinbase short candle row throws malformed") {
            try await expectThrows(FeedError.malformed("coinbase candle row")) {
                _ = try CoinbaseParser.bars(from: Data("[[1,2,3]]".utf8))
            }
        },
        Check(name: "Timestamp parses nanosecond RFC3339") {
            let quotes = try AlpacaParser.snapshotQuotes(from: Data(alpacaSnapshots.utf8))
            try expectClose(quotes.first?.time.timeIntervalSince1970, 1714577400.123, tolerance: 0.01)
        },
        Check(name: "Alpaca stream control messages") {
            try expectEqual(try AlpacaParser.events(from: Data(#"[{"T":"success","msg":"connected"}]"#.utf8)), [.connected])
            try expectEqual(try AlpacaParser.events(from: Data(#"[{"T":"success","msg":"authenticated"}]"#.utf8)), [.authenticated])
            try expectEqual(try AlpacaParser.events(from: Data(#"[{"T":"subscription","trades":["AAPL"]}]"#.utf8)), [.subscribed])
            try expectEqual(try AlpacaParser.events(from: Data(#"[{"T":"error","code":402,"msg":"auth failed"}]"#.utf8)), [.failure("auth failed (402)")])
        },
        Check(name: "Alpaca trade message becomes a Quote and unknown types are ignored") {
            let payload = #"[{"T":"t","i":96921,"S":"AAPL","x":"D","p":126.55,"s":1,"t":"2021-02-22T15:51:44.208Z","c":["@","I"],"z":"C"},{"T":"b","S":"AAPL"}]"#
            let events = try AlpacaParser.events(from: Data(payload.utf8))
            try expectEqual(events.count, 2)
            guard case .trade(let quote) = events[0] else { throw CheckFailure(description: "not a trade") }
            try expectEqual(quote.symbol, Symbol(venue: .usEquity, ticker: "AAPL"))
            try expectClose(quote.price, 126.55)
            try expectClose(quote.time.timeIntervalSince1970, 1614009104.208, tolerance: 0.01)
            try expectEqual(events[1], .ignored)
        },
        Check(name: "Alpaca auth and subscribe messages") {
            try expectEqual(
                AlpacaParser.authMessage(AlpacaCredentials(keyID: "K", secret: "S")),
                #"{"action":"auth","key":"K","secret":"S"}"#
            )
            try expectEqual(
                AlpacaParser.subscribeMessage(tickers: ["TSLA", "AAPL"]),
                #"{"action":"subscribe","trades":["AAPL","TSLA"]}"#
            )
        },
        Check(name: "Alpaca bars sort ascending and daily times normalise to UTC midnight") {
            let bars = try AlpacaParser.bars(from: Data(alpacaBars.utf8), ticker: "AAPL", interval: .d1)
            try expectEqual(bars.count, 2)
            try expect(bars[0].time < bars[1].time, "ascending")
            try expectEqual(bars[0].time, BarInterval.d1.bucketStart(for: bars[0].time))
            try expectEqual(bars[0], Bar(time: Date(timeIntervalSince1970: 1641168000), open: 180, high: 182.9, low: 179.6, close: 181, volume: 4000))
        },
        Check(name: "Alpaca bars for an absent ticker are empty") {
            try expectEqual(try AlpacaParser.bars(from: Data(#"{"bars":null,"next_page_token":null}"#.utf8), ticker: "AAPL", interval: .m1).count, 0)
        },
        Check(name: "Alpaca snapshots give price, previous close, and skip empty entries") {
            let quotes = try AlpacaParser.snapshotQuotes(from: Data(alpacaSnapshots.utf8))
            try expectEqual(quotes.count, 1)
            try expectClose(quotes[0].price, 190.25)
            try expectClose(quotes[0].reference, 188)
        },
        Check(name: "Symbol parsing accepts VENUE:TICKER and rejects the rest") {
            try expectEqual(Symbol("coinbase:btc-usd"), Symbol(venue: .coinbase, ticker: "BTC-USD"))
            try expectEqual(Symbol("US:AAPL")?.id, "US:AAPL")
            try expect(Symbol("NOPE:X") == nil, "unknown venue")
            try expect(Symbol("COINBASE:") == nil, "empty ticker")
            try expect(Symbol("AAPL") == nil, "no venue")
        },
    ]
}
