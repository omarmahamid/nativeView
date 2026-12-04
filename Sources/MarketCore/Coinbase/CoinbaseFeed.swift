import Foundation

public struct CoinbaseFeed: MarketFeed {
    public let venue = Venue.coinbase
    private let session: URLSession
    private let socketURL: URL
    private let restBase: String

    public init(
        session: URLSession = .shared,
        socketURL: URL = URL(string: "wss://ws-feed.exchange.coinbase.com")!,
        restBase: String = CoinbaseRequests.defaultBase
    ) {
        self.session = session
        self.socketURL = socketURL
        self.restBase = restBase
    }

    public func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error> {
        let session = session
        let socketURL = socketURL
        return makeQuoteStream { continuation in
            let connection = WebSocketConnection(request: HTTPFetch.request(socketURL), session: session)
            let pinger = connection.keepAlive()
            defer {
                pinger.cancel()
                connection.close()
            }
            try await connection.send(CoinbaseParser.subscribeMessage(tickers: tickers))
            while true {
                let data = try await connection.receive()
                guard let message = try? CoinbaseParser.message(from: data) else { continue }
                switch message {
                case .quote(let quote): continuation.yield(quote)
                case .failure(let reason): throw FeedError.rejected(reason)
                case .subscribed, .ignored: continue
                }
            }
        }
    }

    public func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar] {
        guard let url = CoinbaseRequests.candlesURL(base: restBase, ticker: ticker, interval: interval, limit: limit, before: before) else {
            throw FeedError.malformed("candles url")
        }
        let data = try await HTTPFetch.data(for: HTTPFetch.request(url), session: session)
        return Array(try CoinbaseParser.bars(from: data).suffix(max(limit, 0)))
    }
}
