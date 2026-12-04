import Foundation

enum AlpacaRequests {
    static let dataBase = "https://data.alpaca.markets"
    static let streamURL = "wss://stream.data.alpaca.markets/v2/iex"

    static func headers(_ credentials: AlpacaCredentials) -> [String: String] {
        ["APCA-API-KEY-ID": credentials.keyID, "APCA-API-SECRET-KEY": credentials.secret]
    }

    static func barsURL(ticker: String, interval: BarInterval, limit: Int, now: Date, base: String = dataBase) -> URL? {
        var components = URLComponents(string: base + "/v2/stocks/bars")
        components?.queryItems = [
            URLQueryItem(name: "symbols", value: ticker),
            URLQueryItem(name: "timeframe", value: timeframe(interval)),
            URLQueryItem(name: "start", value: now.addingTimeInterval(-lookback(interval)).formatted(.iso8601)),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "feed", value: "iex"),
            URLQueryItem(name: "sort", value: "desc"),
        ]
        return components?.url
    }

    static func snapshotsURL(tickers: Set<String>, base: String = dataBase) -> URL? {
        var components = URLComponents(string: base + "/v2/stocks/snapshots")
        components?.queryItems = [
            URLQueryItem(name: "symbols", value: tickers.sorted().joined(separator: ",")),
            URLQueryItem(name: "feed", value: "iex"),
        ]
        return components?.url
    }

    static func timeframe(_ interval: BarInterval) -> String {
        switch interval {
        case .m1: "1Min"
        case .m5: "5Min"
        case .m15: "15Min"
        case .h1: "1Hour"
        case .d1: "1Day"
        }
    }

    static func lookback(_ interval: BarInterval) -> TimeInterval {
        let day: TimeInterval = 86400
        switch interval {
        case .m1: return 6 * day
        case .m5: return 20 * day
        case .m15: return 45 * day
        case .h1: return 200 * day
        case .d1: return 800 * day
        }
    }
}
