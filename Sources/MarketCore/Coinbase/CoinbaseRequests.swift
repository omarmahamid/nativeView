import Foundation

public enum CoinbaseRequests {
    public static let defaultBase = "https://api.exchange.coinbase.com"
    public static let maxCandles = 300

    private static let productCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._"))

    public static func candlesURL(base: String = defaultBase, ticker: String, interval: BarInterval, limit: Int, before: Date?) -> URL? {
        let product = ticker.addingPercentEncoding(withAllowedCharacters: productCharacters) ?? ticker
        var components = URLComponents(string: base + "/products/\(product)/candles")
        var items = [URLQueryItem(name: "granularity", value: String(Int(interval.seconds)))]
        if let before {
            let end = before.addingTimeInterval(-1)
            let count = min(max(limit, 1), maxCandles)
            let start = before.addingTimeInterval(-interval.seconds * Double(count))
            items.append(URLQueryItem(name: "start", value: start.formatted(.iso8601)))
            items.append(URLQueryItem(name: "end", value: end.formatted(.iso8601)))
        }
        components?.queryItems = items
        return components?.url
    }
}
