import Foundation

public struct MarketSnapshot: Codable, Sendable, Equatable {
    public struct Selection: Codable, Sendable, Equatable {
        public let symbol: String
        public let interval: String

        public init(symbol: String, interval: String) {
            self.symbol = symbol
            self.interval = interval
        }
    }

    public struct QuoteEntry: Codable, Sendable, Equatable {
        public let symbol: String
        public let price: Double?
        public let time: Date?
        public let changeFraction: Double?
    }

    public let generatedAt: Date
    public let selected: Selection?
    public let quotes: [QuoteEntry]
    public let feeds: [String: String]
    public let chartCSV: String?

    public static func make(
        generatedAt: Date,
        selection: (symbol: Symbol, interval: BarInterval)?,
        watchlist: [Symbol],
        quotes: [Symbol: Quote],
        statuses: [Venue: FeedStatus],
        chartCSV: String?
    ) -> MarketSnapshot {
        MarketSnapshot(
            generatedAt: generatedAt,
            selected: selection.map { Selection(symbol: $0.symbol.id, interval: $0.interval.rawValue) },
            quotes: watchlist.map { symbol in
                let quote = quotes[symbol]
                return QuoteEntry(symbol: symbol.id, price: quote?.price, time: quote?.time, changeFraction: quote?.changeFraction)
            },
            feeds: Dictionary(uniqueKeysWithValues: Venue.allCases.map { ($0.rawValue, (statuses[$0] ?? .idle).exportText) }),
            chartCSV: chartCSV
        )
    }

    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}

extension FeedStatus {
    public var exportText: String {
        switch self {
        case .idle: "idle"
        case .connecting: "connecting"
        case .live: "live"
        case .needsCredentials: "needs_credentials"
        case .failed(let reason): "failed: \(reason)"
        }
    }
}
