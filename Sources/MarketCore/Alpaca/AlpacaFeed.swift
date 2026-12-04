import Foundation

public struct AlpacaFeed: MarketFeed {
    public let venue = Venue.usEquity
    private let credentials: AlpacaCredentialProvider
    private let session: URLSession

    public init(credentials: @escaping AlpacaCredentialProvider, session: URLSession = .shared) {
        self.credentials = credentials
        self.session = session
    }

    public func quotes(for tickers: Set<String>) -> AsyncThrowingStream<Quote, Error> {
        let credentials = credentials
        let session = session
        return makeQuoteStream { continuation in
            guard let keys = credentials() else { throw FeedError.missingCredentials }
            let references = try await Self.yieldSnapshots(tickers: tickers, keys: keys, session: session, into: continuation)
            try await Self.pumpTrades(tickers: tickers, keys: keys, session: session, references: references, into: continuation)
        }
    }

    public func bars(ticker: String, interval: BarInterval, limit: Int, before: Date?) async throws -> [Bar] {
        guard let keys = credentials() else { throw FeedError.missingCredentials }
        guard let url = AlpacaRequests.barsURL(ticker: ticker, interval: interval, limit: limit, now: Date(), before: before) else {
            throw FeedError.malformed("bars url")
        }
        let data = try await HTTPFetch.data(for: HTTPFetch.request(url, headers: AlpacaRequests.headers(keys)), session: session)
        return try AlpacaParser.bars(from: data, ticker: ticker, interval: interval)
    }

    private static func yieldSnapshots(
        tickers: Set<String>,
        keys: AlpacaCredentials,
        session: URLSession,
        into continuation: AsyncThrowingStream<Quote, Error>.Continuation
    ) async throws -> [String: Double] {
        guard let url = AlpacaRequests.snapshotsURL(tickers: tickers) else { throw FeedError.malformed("snapshots url") }
        let snapshots: [Quote]
        do {
            let data = try await HTTPFetch.data(for: HTTPFetch.request(url, headers: AlpacaRequests.headers(keys)), session: session)
            snapshots = try AlpacaParser.snapshotQuotes(from: data)
        } catch FeedError.rejected(let reason) {
            throw FeedError.rejected(reason)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return [:]
        }
        var references: [String: Double] = [:]
        for quote in snapshots {
            if let reference = quote.reference { references[quote.symbol.ticker] = reference }
            continuation.yield(quote)
        }
        return references
    }

    private static func pumpTrades(
        tickers: Set<String>,
        keys: AlpacaCredentials,
        session: URLSession,
        references: [String: Double],
        into continuation: AsyncThrowingStream<Quote, Error>.Continuation
    ) async throws {
        guard let socketURL = URL(string: AlpacaRequests.streamURL) else { throw FeedError.malformed("stream url") }
        let connection = WebSocketConnection(request: HTTPFetch.request(socketURL), session: session)
        let pinger = connection.keepAlive()
        defer {
            pinger.cancel()
            connection.close()
        }
        while true {
            let data = try await connection.receive()
            for event in try AlpacaParser.events(from: data) {
                switch event {
                case .connected: try await connection.send(AlpacaParser.authMessage(keys))
                case .authenticated: try await connection.send(AlpacaParser.subscribeMessage(tickers: tickers))
                case .failure(let reason): throw FeedError.rejected(reason)
                case .trade(let trade):
                    continuation.yield(Quote(
                        symbol: trade.symbol,
                        price: trade.price,
                        time: trade.time,
                        reference: references[trade.symbol.ticker]
                    ))
                case .subscribed, .ignored: continue
                }
            }
        }
    }
}
