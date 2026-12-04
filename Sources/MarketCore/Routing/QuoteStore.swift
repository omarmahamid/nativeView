import Foundation
import Observation

@MainActor
@Observable
public final class QuoteStore: RouterSink {
    public private(set) var quotes: [Symbol: Quote] = [:]
    public private(set) var statuses: [Venue: FeedStatus] = [:]

    public init() {}

    public func quote(for symbol: Symbol) -> Quote? {
        quotes[symbol]
    }

    public func status(for venue: Venue) -> FeedStatus {
        statuses[venue] ?? .idle
    }

    public func receive(_ quote: Quote) {
        quotes[quote.symbol] = quote
    }

    public func receive(status: FeedStatus, for venue: Venue) {
        statuses[venue] = status
    }
}
