import Foundation

public enum AlpacaStreamEvent: Sendable, Equatable {
    case connected
    case authenticated
    case subscribed
    case trade(Quote)
    case failure(String)
    case ignored
}

public enum AlpacaParser {
    private struct StreamWire: Decodable {
        let kind: String
        let symbol: String?
        let price: Double?
        let time: String?
        let message: String?
        let code: Int?

        enum CodingKeys: String, CodingKey {
            case kind = "T"
            case symbol = "S"
            case price = "p"
            case time = "t"
            case message = "msg"
            case code
        }
    }

    private struct BarWire: Decodable {
        let time: String
        let open: Double
        let high: Double
        let low: Double
        let close: Double
        let volume: Double

        enum CodingKeys: String, CodingKey {
            case time = "t", open = "o", high = "h", low = "l", close = "c", volume = "v"
        }
    }

    private struct BarsEnvelope: Decodable {
        let bars: [String: [BarWire]]?
    }

    private struct TradeWire: Decodable {
        let price: Double
        let time: String

        enum CodingKeys: String, CodingKey {
            case price = "p", time = "t"
        }
    }

    private struct DailyBarWire: Decodable {
        let close: Double

        enum CodingKeys: String, CodingKey {
            case close = "c"
        }
    }

    private struct SnapshotWire: Decodable {
        let latestTrade: TradeWire?
        let prevDailyBar: DailyBarWire?
    }

    public static func authMessage(_ credentials: AlpacaCredentials) -> String {
        let payload: [String: String] = ["action": "auth", "key": credentials.keyID, "secret": credentials.secret]
        return json(payload)
    }

    public static func subscribeMessage(tickers: Set<String>) -> String {
        let payload: [String: Any] = ["action": "subscribe", "trades": tickers.sorted()]
        return json(payload)
    }

    public static func events(from data: Data) throws -> [AlpacaStreamEvent] {
        let wires: [StreamWire]
        do {
            wires = try JSONDecoder().decode([StreamWire].self, from: data)
        } catch {
            throw FeedError.malformed("alpaca stream message")
        }
        return wires.map(event(from:))
    }

    public static func bars(from data: Data, ticker: String, interval: BarInterval) throws -> [Bar] {
        let envelope: BarsEnvelope
        do {
            envelope = try JSONDecoder().decode(BarsEnvelope.self, from: data)
        } catch {
            throw FeedError.malformed("alpaca bars")
        }
        let wires = envelope.bars?[ticker] ?? []
        let bars = try wires.map { wire -> Bar in
            guard let time = Timestamp.parse(wire.time) else { throw FeedError.malformed("alpaca bar time") }
            return Bar(
                time: interval.bucketStart(for: time),
                open: wire.open, high: wire.high, low: wire.low, close: wire.close, volume: wire.volume
            )
        }
        return bars.sorted { $0.time < $1.time }
    }

    public static func snapshotQuotes(from data: Data) throws -> [Quote] {
        let snapshots: [String: SnapshotWire]
        do {
            snapshots = try JSONDecoder().decode([String: SnapshotWire].self, from: data)
        } catch {
            throw FeedError.malformed("alpaca snapshots")
        }
        return snapshots.compactMap { ticker, snapshot in
            guard let trade = snapshot.latestTrade, let time = Timestamp.parse(trade.time) else { return nil }
            return Quote(
                symbol: Symbol(venue: .usEquity, ticker: ticker),
                price: trade.price,
                time: time,
                reference: snapshot.prevDailyBar?.close
            )
        }
    }

    private static func event(from wire: StreamWire) -> AlpacaStreamEvent {
        switch wire.kind {
        case "success":
            switch wire.message {
            case "connected": return .connected
            case "authenticated": return .authenticated
            default: return .ignored
            }
        case "subscription": return .subscribed
        case "error":
            let detail = wire.message ?? "unknown error"
            return .failure(wire.code.map { "\(detail) (\($0))" } ?? detail)
        case "t":
            guard let symbol = wire.symbol, let price = wire.price, let time = wire.time.flatMap(Timestamp.parse) else { return .ignored }
            return .trade(Quote(symbol: Symbol(venue: .usEquity, ticker: symbol), price: price, time: time))
        default: return .ignored
        }
    }

    private static func json(_ payload: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}
