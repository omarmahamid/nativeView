import Foundation

public enum CoinbaseMessage: Sendable, Equatable {
    case quote(Quote)
    case subscribed
    case failure(String)
    case ignored
}

public enum CoinbaseParser {
    private struct Wire: Decodable {
        let type: String
        let productId: String?
        let price: String?
        let open24h: String?
        let time: String?
        let message: String?
        let reason: String?

        enum CodingKeys: String, CodingKey {
            case type, price, time, message, reason
            case productId = "product_id"
            case open24h = "open_24h"
        }
    }

    public static func subscribeMessage(tickers: Set<String>) -> String {
        let products = tickers.sorted().map { "\"\($0)\"" }.joined(separator: ",")
        return "{\"type\":\"subscribe\",\"product_ids\":[\(products)],\"channels\":[\"ticker\"]}"
    }

    public static func message(from data: Data) throws -> CoinbaseMessage {
        let wire: Wire
        do {
            wire = try JSONDecoder().decode(Wire.self, from: data)
        } catch {
            throw FeedError.malformed("coinbase message")
        }
        switch wire.type {
        case "ticker": return quote(from: wire).map(CoinbaseMessage.quote) ?? .ignored
        case "subscriptions": return .subscribed
        case "error": return .failure(wire.reason ?? wire.message ?? "unknown error")
        default: return .ignored
        }
    }

    public static func bars(from data: Data) throws -> [Bar] {
        let rows: [[Double]]
        do {
            rows = try JSONDecoder().decode([[Double]].self, from: data)
        } catch {
            throw FeedError.malformed("coinbase candles")
        }
        let bars = try rows.map { row -> Bar in
            guard row.count >= 6 else { throw FeedError.malformed("coinbase candle row") }
            return Bar(
                time: Date(timeIntervalSince1970: row[0]),
                open: row[3], high: row[2], low: row[1], close: row[4], volume: row[5]
            )
        }
        return bars.sorted { $0.time < $1.time }
    }

    private static func quote(from wire: Wire) -> Quote? {
        guard let product = wire.productId,
              let price = wire.price.flatMap(Double.init),
              let time = wire.time.flatMap(Timestamp.parse)
        else { return nil }
        return Quote(
            symbol: Symbol(venue: .coinbase, ticker: product),
            price: price,
            time: time,
            reference: wire.open24h.flatMap(Double.init)
        )
    }
}
