import Foundation

public enum Venue: String, Codable, Sendable, CaseIterable, Hashable {
    case coinbase = "COINBASE"
    case usEquity = "US"
}

public struct Symbol: Codable, Sendable, Hashable, Identifiable, CustomStringConvertible {
    public let venue: Venue
    public let ticker: String

    public init(venue: Venue, ticker: String) {
        self.venue = venue
        self.ticker = ticker.uppercased()
    }

    public init?(_ text: String) {
        let parts = text.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let venue = Venue(rawValue: parts[0].uppercased()), !parts[1].isEmpty else { return nil }
        self.init(venue: venue, ticker: parts[1])
    }

    public var id: String { "\(venue.rawValue):\(ticker)" }
    public var description: String { id }
}

public struct Quote: Sendable, Hashable {
    public let symbol: Symbol
    public let price: Double
    public let time: Date
    public let reference: Double?

    public init(symbol: Symbol, price: Double, time: Date, reference: Double? = nil) {
        self.symbol = symbol
        self.price = price
        self.time = time
        self.reference = reference
    }

    public var changeFraction: Double? {
        guard let reference, reference != 0 else { return nil }
        return (price - reference) / reference
    }
}

public enum BarInterval: String, Codable, Sendable, CaseIterable, Hashable {
    case m1 = "1m", m5 = "5m", m15 = "15m", h1 = "1h", d1 = "1d"

    public var seconds: TimeInterval {
        switch self {
        case .m1: 60
        case .m5: 300
        case .m15: 900
        case .h1: 3600
        case .d1: 86400
        }
    }

    public func bucketStart(for time: Date) -> Date {
        Date(timeIntervalSince1970: (time.timeIntervalSince1970 / seconds).rounded(.down) * seconds)
    }
}

public struct Bar: Codable, Sendable, Hashable {
    public var time: Date
    public var open: Double
    public var high: Double
    public var low: Double
    public var close: Double
    public var volume: Double

    public init(time: Date, open: Double, high: Double, low: Double, close: Double, volume: Double) {
        self.time = time
        self.open = open
        self.high = high
        self.low = low
        self.close = close
        self.volume = volume
    }
}
