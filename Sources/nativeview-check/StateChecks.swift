import Foundation
import MarketCore

enum StateChecks {
    static let origin = Date(timeIntervalSince1970: 1_700_006_400)
    static let btc = Symbol(venue: .coinbase, ticker: "BTC-USD")
    static let eth = Symbol(venue: .coinbase, ticker: "ETH-USD")

    static func bar(_ offset: TimeInterval, open: Double = 100, high: Double = 110, low: Double = 90, close: Double = 105, volume: Double = 7) -> Bar {
        Bar(time: origin.addingTimeInterval(offset), open: open, high: high, low: low, close: close, volume: volume)
    }

    static let all: [Check] = [
        Check(name: "BarSeries folds a tick into the current bar") {
            let bars = [bar(0), bar(60)]
            let quote = Quote(symbol: btc, price: 120, time: origin.addingTimeInterval(90))
            let folded = BarSeries.folding(quote, into: bars, interval: .m1)
            try expectEqual(folded.count, 2)
            try expectEqual(folded[1], Bar(time: bars[1].time, open: 100, high: 120, low: 90, close: 120, volume: 7))
            let lower = BarSeries.folding(Quote(symbol: btc, price: 80, time: origin.addingTimeInterval(100)), into: folded, interval: .m1)
            try expectEqual(lower[1].low, 80)
            try expectEqual(lower[1].high, 120)
        },
        Check(name: "BarSeries opens a new bar across the interval boundary") {
            let bars = [bar(0), bar(60)]
            let quote = Quote(symbol: btc, price: 99, time: origin.addingTimeInterval(125))
            let folded = BarSeries.folding(quote, into: bars, interval: .m1)
            try expectEqual(folded.count, 3)
            try expectEqual(folded[2], Bar(time: origin.addingTimeInterval(120), open: 99, high: 99, low: 99, close: 99, volume: 0))
            try expectEqual(folded[1], bars[1])
        },
        Check(name: "BarSeries ignores a stale tick and seeds an empty series") {
            let bars = [bar(0), bar(60)]
            let stale = Quote(symbol: btc, price: 1, time: origin.addingTimeInterval(10))
            try expectEqual(BarSeries.folding(stale, into: bars, interval: .m1), bars)
            let seeded = BarSeries.folding(stale, into: [], interval: .m5)
            try expectEqual(seeded.count, 1)
            try expectEqual(seeded[0].time, BarInterval.m5.bucketStart(for: stale.time))
        },
        Check(name: "BarCache round trip returns newest N ascending") {
            let directory = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let cache = try BarCache(directory: directory)
            let bars = [bar(0), bar(60, close: 106), bar(120, close: 107)]
            try await cache.upsert(bars, symbol: btc, interval: .m1)
            try expectEqual(try await cache.load(symbol: btc, interval: .m1, limit: 2), [bars[1], bars[2]])
            try expectEqual(try await cache.load(symbol: btc, interval: .m1, limit: 10), bars)
            try expectEqual(try await cache.load(symbol: eth, interval: .m1, limit: 10).count, 0)
            try expectEqual(try await cache.load(symbol: btc, interval: .m5, limit: 10).count, 0)
        },
        Check(name: "BarCache upsert overwrites the same key and survives reopen") {
            let directory = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let cache = try BarCache(directory: directory)
            try await cache.upsert([bar(0), bar(60)], symbol: btc, interval: .m1)
            let revised = bar(60, open: 101, high: 130, low: 95, close: 125, volume: 99)
            try await cache.upsert([revised], symbol: btc, interval: .m1)
            let loaded = try await cache.load(symbol: btc, interval: .m1, limit: 10)
            try expectEqual(loaded.count, 2)
            try expectEqual(loaded[1], revised)
            let reopened = try BarCache(directory: directory)
            try expectEqual(try await reopened.load(symbol: btc, interval: .m1, limit: 10), loaded)
        },
        Check(name: "AlertEngine fires once then disarms") {
            let rule = AlertRule(symbol: btc, direction: .above, price: 100)
            let miss = AlertEngine.evaluate([rule], quote: Quote(symbol: btc, price: 99.9, time: origin))
            try expectEqual(miss.fired.count, 0)
            try expectEqual(miss.rules, [rule])
            let hit = AlertEngine.evaluate(miss.rules, quote: Quote(symbol: btc, price: 100.5, time: origin))
            try expectEqual(hit.fired.count, 1)
            try expectEqual(hit.rules[0].state, .fired(at: origin))
            let again = AlertEngine.evaluate(hit.rules, quote: Quote(symbol: btc, price: 120, time: origin))
            try expectEqual(again.fired.count, 0)
            try expectEqual(again.rules, hit.rules)
        },
        Check(name: "AlertEngine below rule and symbol isolation") {
            let below = AlertRule(symbol: btc, direction: .below, price: 50)
            let other = AlertRule(symbol: eth, direction: .below, price: 50)
            let result = AlertEngine.evaluate([below, other], quote: Quote(symbol: btc, price: 49, time: origin))
            try expectEqual(result.fired.map(\.id), [below.id])
            try expectEqual(result.rules[1].state, .armed)
        },
        Check(name: "Alert rules persist as JSON and reload equal") {
            let directory = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let file = JSONFile<[AlertRule]>(url: directory.appendingPathComponent("alerts.json"))
            let rules = [
                AlertRule(symbol: btc, direction: .above, price: 70000),
                AlertRule(symbol: eth, direction: .below, price: 2000, state: .fired(at: origin)),
            ]
            try file.save(rules)
            try expectEqual(file.load(), rules)
        },
        Check(name: "Backoff doubles and caps") {
            let backoff = Backoff(base: 1, cap: 30)
            try expectEqual([1, 2, 3, 4, 5, 6, 7].map { backoff.delay(afterFailures: $0) }, [1, 2, 4, 8, 16, 30, 30])
            try expectEqual(backoff.delay(afterFailures: 500), 30)
        },
        Check(name: "Keychain credentials save, load, overwrite and delete") {
            let store = KeychainCredentialStore(service: "com.nativeview.check.\(UUID().uuidString)")
            defer { try? store.delete() }
            try expect(store.load() == nil, "empty at start")
            try store.save(AlpacaCredentials(keyID: "id1", secret: "s1"))
            try expectEqual(store.load(), AlpacaCredentials(keyID: "id1", secret: "s1"))
            try store.save(AlpacaCredentials(keyID: "id2", secret: "s2"))
            try expectEqual(store.load(), AlpacaCredentials(keyID: "id2", secret: "s2"))
            try store.delete()
            try expect(store.load() == nil, "empty after delete")
        },
    ]
}
