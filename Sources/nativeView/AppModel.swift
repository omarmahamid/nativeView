import Foundation
import MarketCore
import MarketTools
import Observation

struct AlertBanner: Identifiable, Equatable {
    let id = UUID()
    let text: String
}

enum RouterCommand: Sendable {
    case follow(Set<Symbol>)
    case reconnect(Venue)
}

@MainActor
@Observable
final class AppModel: RouterSink {
    let store = QuoteStore()
    let chart = ChartModel()
    let agent = AgentController()
    let cache: BarCache?
    private(set) var watchlist: [Symbol]
    private(set) var alerts: [AlertRule]
    private(set) var banners: [AlertBanner] = []
    private(set) var credentialRevision = 0
    private(set) var hasCredentials: Bool
    var selection: Symbol?
    var interval = BarInterval.m5
    var inspector = InspectorPanel.none

    @ObservationIgnored private let feeds: [Venue: any MarketFeed]
    @ObservationIgnored private let keychain = KeychainCredentialStore()
    @ObservationIgnored private let watchlistFile: JSONFile<[Symbol]>
    @ObservationIgnored private let alertsFile: JSONFile<[AlertRule]>
    @ObservationIgnored private var router: FeedRouter?
    @ObservationIgnored private var commands: AsyncStream<RouterCommand>.Continuation?
    @ObservationIgnored private var commandTask: Task<Void, Never>?
    @ObservationIgnored private var pendingQuotes: [Symbol: Quote] = [:]
    @ObservationIgnored private var publishTask: Task<Void, Never>?
    @ObservationIgnored var toolServer: ToolSocketServer?

    private static let publishInterval = Duration.milliseconds(250)

    init() {
        let directory = AppDirectories.support()
        watchlistFile = JSONFile(url: directory.appendingPathComponent("watchlist.json"))
        alertsFile = JSONFile(url: directory.appendingPathComponent("alerts.json"))
        let savedWatchlist = watchlistFile.load() ?? SymbolCatalog.defaultWatchlist
        watchlist = savedWatchlist
        alerts = alertsFile.load() ?? []
        selection = savedWatchlist.first
        cache = try? BarCache(directory: directory)
        let store = keychain
        hasCredentials = store.exists()
        feeds = [
            .coinbase: CoinbaseFeed(),
            .usEquity: AlpacaFeed(credentials: { store.load() }),
        ]
    }

    func feed(for venue: Venue) -> any MarketFeed {
        guard let feed = feeds[venue] else { return CoinbaseFeed() }
        return feed
    }

    func start() {
        guard router == nil else { return }
        let router = FeedRouter(feeds: Array(feeds.values), sink: self)
        self.router = router
        let (stream, continuation) = AsyncStream.makeStream(of: RouterCommand.self)
        commands = continuation
        commandTask = Task {
            for await command in stream {
                switch command {
                case .follow(let symbols): await router.follow(symbols)
                case .reconnect(let venue): await router.reconnect(venue)
                }
            }
        }
        continuation.yield(.follow(Set(watchlist)))
        publishTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.publishInterval)
                publishPending()
            }
        }
        NotificationPoster.requestAuthorization()
        startToolServer()
    }

    func receive(_ quote: Quote) {
        pendingQuotes[quote.symbol] = quote
        chart.apply(quote)
        evaluateAlerts(for: quote)
    }

    private func publishPending() {
        guard !pendingQuotes.isEmpty else { return }
        for quote in pendingQuotes.values {
            store.receive(quote)
        }
        pendingQuotes.removeAll(keepingCapacity: true)
        chart.publishPending()
    }

    func receive(status: FeedStatus, for venue: Venue) {
        store.receive(status: status, for: venue)
    }

    func addSymbol(_ symbol: Symbol) {
        if !watchlist.contains(symbol) {
            watchlist.append(symbol)
            persistWatchlist()
        }
        selection = symbol
    }

    func removeSymbol(_ symbol: Symbol) {
        guard let index = watchlist.firstIndex(of: symbol) else { return }
        watchlist.remove(at: index)
        alerts.removeAll { $0.symbol == symbol }
        if selection == symbol {
            selection = watchlist.indices.contains(index) ? watchlist[index] : watchlist.last
        }
        persistWatchlist()
        persistAlerts()
    }

    func addAlert(symbol: Symbol, direction: AlertDirection, price: Double) {
        alerts.append(AlertRule(symbol: symbol, direction: direction, price: price))
        persistAlerts()
    }

    func removeAlert(_ id: UUID) {
        alerts.removeAll { $0.id == id }
        persistAlerts()
    }

    func dismissBanner(_ id: UUID) {
        banners.removeAll { $0.id == id }
    }

    func saveCredentials(_ credentials: AlpacaCredentials) throws {
        try keychain.save(credentials)
        credentialsChanged()
    }

    func clearCredentials() throws {
        try keychain.delete()
        credentialsChanged()
    }

    private func credentialsChanged() {
        hasCredentials = keychain.exists()
        credentialRevision += 1
        commands?.yield(.reconnect(.usEquity))
    }

    private func persistWatchlist() {
        try? watchlistFile.save(watchlist)
        commands?.yield(.follow(Set(watchlist)))
    }

    private func persistAlerts() {
        try? alertsFile.save(alerts)
    }

    private func evaluateAlerts(for quote: Quote) {
        let evaluation = AlertEngine.evaluate(alerts, quote: quote)
        guard !evaluation.fired.isEmpty else { return }
        alerts = evaluation.rules
        persistAlerts()
        for rule in evaluation.fired {
            let text = "\(rule.symbol.ticker) crossed \(rule.direction.rawValue) \(Format.price(rule.price)) (now \(Format.price(quote.price)))"
            let banner = AlertBanner(text: text)
            banners.append(banner)
            NotificationPoster.post(title: "Price alert", body: text)
            expire(banner.id)
        }
    }

    private func expire(_ id: UUID) {
        Task {
            try? await Task.sleep(for: .seconds(10))
            dismissBanner(id)
        }
    }
}
