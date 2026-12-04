import Foundation

public actor FeedRouter {
    private struct Run {
        let id: UUID
        let tickers: Set<String>
        let task: Task<Void, Never>
    }

    private let feeds: [Venue: any MarketFeed]
    private let sink: any RouterSink
    private let backoff: Backoff
    private var runs: [Venue: Run] = [:]
    private var statuses: [Venue: FeedStatus] = [:]
    private var following: Set<Symbol> = []

    public init(feeds: [any MarketFeed], sink: any RouterSink, backoff: Backoff = Backoff()) {
        self.feeds = Dictionary(uniqueKeysWithValues: feeds.map { ($0.venue, $0) })
        self.sink = sink
        self.backoff = backoff
    }

    public func follow(_ symbols: Set<Symbol>) async {
        following = symbols
        for venue in feeds.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            await reconcile(venue, restart: false)
        }
    }

    public func reconnect(_ venue: Venue) async {
        await reconcile(venue, restart: true)
    }

    public func stop() async {
        await follow([])
    }

    private func reconcile(_ venue: Venue, restart: Bool) async {
        guard let feed = feeds[venue] else { return }
        let tickers = Set(following.filter { $0.venue == venue }.map(\.ticker))
        let current = runs[venue]
        if tickers.isEmpty {
            current?.task.cancel()
            runs[venue] = nil
            await setStatus(.idle, for: venue)
            return
        }
        guard restart || current?.tickers != tickers else { return }
        current?.task.cancel()
        let id = UUID()
        let task = Task { await self.drive(feed: feed, tickers: tickers, runID: id) }
        runs[venue] = Run(id: id, tickers: tickers, task: task)
    }

    private func drive(feed: any MarketFeed, tickers: Set<String>, runID: UUID) async {
        let venue = feed.venue
        var failures = 0
        while !Task.isCancelled {
            await report(.connecting, venue: venue, runID: runID)
            var failure = "disconnected"
            do {
                for try await quote in feed.quotes(for: tickers) {
                    failures = 0
                    await report(.live, venue: venue, runID: runID)
                    await deliver(quote, venue: venue, runID: runID)
                }
            } catch FeedError.missingCredentials {
                await report(.needsCredentials, venue: venue, runID: runID)
                return
            } catch {
                failure = error.feedMessage
            }
            guard !Task.isCancelled else { return }
            failures += 1
            await report(.failed(failure), venue: venue, runID: runID)
            try? await Task.sleep(for: .seconds(backoff.delay(afterFailures: failures)))
        }
    }

    private func report(_ status: FeedStatus, venue: Venue, runID: UUID) async {
        guard runs[venue]?.id == runID else { return }
        await setStatus(status, for: venue)
    }

    private func deliver(_ quote: Quote, venue: Venue, runID: UUID) async {
        guard runs[venue]?.id == runID else { return }
        await sink.receive(quote)
    }

    private func setStatus(_ status: FeedStatus, for venue: Venue) async {
        guard statuses[venue] != status else { return }
        statuses[venue] = status
        await sink.receive(status: status, for: venue)
    }
}
