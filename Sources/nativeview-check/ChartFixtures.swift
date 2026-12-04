import Foundation
import MarketCore

enum ChartFixtures {
    static let utc = TimeZone(secondsFromGMT: 0) ?? .current
    static let kolkata = TimeZone(identifier: "Asia/Kolkata") ?? .current
    static let newYork = TimeZone(identifier: "America/New_York") ?? .current

    static func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso) ?? Date(timeIntervalSince1970: 0)
    }

    static func bars(from start: String, count: Int, step: TimeInterval, base: Double = 100) -> [Bar] {
        let origin = date(start)
        return (0..<count).map { index in
            let close = base + Double(index % 17) + Double(index) * 0.01
            return Bar(
                time: origin.addingTimeInterval(Double(index) * step),
                open: close - 0.5, high: close + 1, low: close - 1.5, close: close, volume: 10 + Double(index % 5)
            )
        }
    }

    static func labels(_ layout: TimeAxisLayout) -> [String] { layout.ticks.map(\.label) }

    static func isClock(_ label: String) -> Bool {
        let parts = label.split(separator: ":")
        return parts.count == 2 && parts.allSatisfy { $0.count == 2 && $0.allSatisfy(\.isNumber) }
    }
}

struct PagedFeed: MarketFeed {
    let venue = Venue.coinbase
    let history: [Bar]
    let failing: Bool

    init(history: [Bar], failing: Bool = false) {
        self.history = history
        self.failing = failing
    }

    func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar] {
        if failing { throw FeedError.transport("offline") }
        let eligible = history.filter { before == nil || $0.time < (before ?? .distantFuture) }
        return Array(eligible.suffix(limit))
    }
}
