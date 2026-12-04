import Foundation

public struct HistoryMerge: Equatable, Sendable {
    public let bars: [Bar]
    public let added: Int
    public let dropped: Int
}

public enum HistoryPaging {
    public static let cap = 2_000
    public static let pageSize = 300

    public static func prepend(_ page: [Bar], to loaded: [Bar], cap: Int = HistoryPaging.cap) -> HistoryMerge {
        guard let boundary = loaded.first?.time else {
            let kept = Array(page.sorted { $0.time < $1.time }.suffix(cap))
            return HistoryMerge(bars: kept, added: kept.count, dropped: 0)
        }
        let older = unique(page.filter { $0.time < boundary })
        let room = max(cap - loaded.count, 0)
        let accepted = Array(older.suffix(room))
        return HistoryMerge(bars: accepted + loaded, added: accepted.count, dropped: 0)
    }

    public static func merge(latest fetched: [Bar], into loaded: [Bar], cap: Int = HistoryPaging.cap) -> HistoryMerge {
        guard let boundary = fetched.first?.time else { return HistoryMerge(bars: loaded, added: 0, dropped: 0) }
        guard let newest = loaded.last?.time, newest >= boundary else {
            let kept = Array(unique(fetched).suffix(cap))
            return HistoryMerge(bars: kept, added: kept.count, dropped: loaded.count)
        }
        let older = loaded.filter { $0.time < boundary }
        let combined = older + unique(fetched)
        let kept = Array(combined.suffix(cap))
        return HistoryMerge(bars: kept, added: combined.count - loaded.count, dropped: combined.count - kept.count)
    }

    private static func unique(_ bars: [Bar]) -> [Bar] {
        var byTime: [Date: Bar] = [:]
        for bar in bars { byTime[bar.time] = bar }
        return byTime.values.sorted { $0.time < $1.time }
    }
}

public enum HistoryLoader {
    public static func olderPage(
        before boundary: Date,
        feed: any MarketFeed,
        symbol: Symbol,
        interval: BarInterval,
        cache: BarCache?
    ) async throws -> [Bar] {
        do {
            let page = try await feed.bars(ticker: symbol.ticker, interval: interval, limit: HistoryPaging.pageSize, before: boundary)
            let older = page.filter { $0.time < boundary }
            try? await cache?.upsert(older, symbol: symbol, interval: interval)
            return older
        } catch FeedError.transport {
            guard let cache else { throw FeedError.transport("offline") }
            return try await cache.load(symbol: symbol, interval: interval, limit: HistoryPaging.pageSize, before: boundary)
        }
    }
}
