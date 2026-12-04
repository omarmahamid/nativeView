import Foundation

public enum FeedError: Error, Sendable, Equatable {
    case missingCredentials
    case rejected(String)
    case transport(String)
    case malformed(String)
}

public enum FeedStatus: Sendable, Equatable {
    case idle
    case connecting
    case live
    case needsCredentials
    case failed(String)
}

public protocol MarketFeed: Sendable {
    var venue: Venue { get }
    func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error>
    func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar]
}

extension MarketFeed {
    public func bars(ticker: String, interval: BarInterval, limit: Int) async throws -> [Bar] {
        try await bars(ticker: ticker, interval: interval, limit: limit, before: nil)
    }
}
