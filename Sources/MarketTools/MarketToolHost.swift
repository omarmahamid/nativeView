import Foundation
import MarketCore

public struct ToolFailure: Error, Sendable, Equatable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }
}

public struct WatchEntry: Sendable, Equatable {
    public let symbol: Symbol
    public let quote: Quote?
    public let status: FeedStatus

    public init(symbol: Symbol, quote: Quote?, status: FeedStatus) {
        self.symbol = symbol
        self.quote = quote
        self.status = status
    }
}

public struct WatchlistReport: Sendable, Equatable {
    public let entries: [WatchEntry]
    public let feeds: [Venue: FeedStatus]

    public init(entries: [WatchEntry], feeds: [Venue: FeedStatus]) {
        self.entries = entries
        self.feeds = feeds
    }
}

public struct OverlayState: Sendable, Equatable {
    public let name: String
    public let enabled: Bool

    public init(name: String, enabled: Bool) {
        self.name = name
        self.enabled = enabled
    }
}

public struct ChartState: Sendable, Equatable {
    public let symbol: Symbol?
    public let interval: BarInterval
    public let overlays: [OverlayState]

    public init(symbol: Symbol?, interval: BarInterval, overlays: [OverlayState]) {
        self.symbol = symbol
        self.interval = interval
        self.overlays = overlays
    }
}

public struct ChartShown: Sendable, Equatable {
    public let state: ChartState
    public let addedToWatchlist: Bool

    public init(state: ChartState, addedToWatchlist: Bool) {
        self.state = state
        self.addedToWatchlist = addedToWatchlist
    }
}

public protocol MarketToolHost: Sendable {
    func watchlistReport() async throws -> WatchlistReport
    func quote(for symbol: Symbol) async throws -> WatchEntry?
    func bars(for symbol: Symbol, interval: BarInterval, limit: Int) async throws -> [Bar]
    func chartState() async throws -> ChartState
    func showChart(_ symbol: Symbol, interval: BarInterval?) async throws -> ChartShown
    func alertRules() async throws -> [AlertRule]
    func createAlert(symbol: Symbol, direction: AlertDirection, price: Double) async throws -> AlertRule
    func deleteAlert(id: UUID) async throws -> AlertRule?
}
