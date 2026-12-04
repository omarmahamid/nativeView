import Foundation
import MarketCore
import MarketTools

actor SyntheticHost: MarketToolHost {
    static let btc = StateChecks.btc
    static let eth = StateChecks.eth
    static let sol = Symbol(venue: .coinbase, ticker: "SOL-USD")
    static let aapl = Symbol(venue: .usEquity, ticker: "AAPL")
    static let slow = Symbol(venue: .coinbase, ticker: "SLOW-USD")
    static let hang = Symbol(venue: .coinbase, ticker: "HANG-USD")
    static let empty = Symbol(venue: .coinbase, ticker: "EMPTY-USD")
    static let failing = Symbol(venue: .coinbase, ticker: "FAIL-USD")
    static let seededAlert = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1") ?? UUID()
    static let barCount = 300

    private(set) var calls: [String] = []
    private var watch = [SyntheticHost.btc, SyntheticHost.eth]
    private var rules: [AlertRule]
    private var shownSymbol: Symbol? = SyntheticHost.btc
    private var shownInterval = BarInterval.m5

    init(seedAlerts: Bool = true) {
        rules = seedAlerts ? [
            AlertRule(id: Self.seededAlert, symbol: Self.btc, direction: .below, price: 90),
            AlertRule(symbol: Self.eth, direction: .above, price: 5000, state: .fired(at: StateChecks.origin)),
        ] : []
    }

    static func bars(count: Int, interval: BarInterval) -> [Bar] {
        (0..<count).map { index in
            Bar(
                time: StateChecks.origin.addingTimeInterval(Double(index) * interval.seconds),
                open: 100 + Double(index),
                high: 102 + Double(index),
                low: 99 + Double(index),
                close: 101 + Double(index),
                volume: 10
            )
        }
    }

    func callNames() -> Set<String> {
        Set(calls.map { String($0.split(separator: ":", maxSplits: 1)[0]) })
    }

    func watchlistReport() async throws -> WatchlistReport {
        calls.append("watchlistReport")
        return WatchlistReport(entries: watch.map(entry), feeds: [.coinbase: .live, .usEquity: .needsCredentials])
    }

    func quote(for symbol: Symbol) async throws -> WatchEntry? {
        calls.append("quote:\(symbol.id)")
        return watch.contains(symbol) ? entry(symbol) : nil
    }

    func bars(for symbol: Symbol, interval: BarInterval, limit: Int) async throws -> [Bar] {
        calls.append("bars:\(symbol.id):\(interval.rawValue):\(limit)")
        switch symbol {
        case Self.aapl: throw FeedError.missingCredentials
        case Self.failing: throw FeedError.rejected("unknown product")
        case Self.empty: return []
        case Self.slow: try await Task.sleep(for: .milliseconds(400))
        case Self.hang: try await Task.sleep(for: .seconds(3))
        default: break
        }
        return Array(Self.bars(count: Self.barCount, interval: interval).suffix(limit))
    }

    func chartState() async throws -> ChartState {
        calls.append("chartState")
        return state()
    }

    func showChart(_ symbol: Symbol, interval: BarInterval?) async throws -> ChartShown {
        calls.append("showChart:\(symbol.id)")
        let added = !watch.contains(symbol)
        if added { watch.append(symbol) }
        shownSymbol = symbol
        if let interval { shownInterval = interval }
        return ChartShown(state: state(), addedToWatchlist: added)
    }

    func alertRules() async throws -> [AlertRule] {
        calls.append("alertRules")
        return rules
    }

    func createAlert(symbol: Symbol, direction: AlertDirection, price: Double) async throws -> AlertRule {
        calls.append("createAlert:\(symbol.id)")
        guard watch.contains(symbol) else { throw ToolFailure("\(symbol.id) is not on the watchlist.") }
        let rule = AlertRule(symbol: symbol, direction: direction, price: price)
        rules.append(rule)
        return rule
    }

    func deleteAlert(id: UUID) async throws -> AlertRule? {
        calls.append("deleteAlert:\(id.uuidString)")
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return nil }
        return rules.remove(at: index)
    }

    private func entry(_ symbol: Symbol) -> WatchEntry {
        let quote = symbol == Self.btc ? Quote(symbol: symbol, price: 102, time: StateChecks.origin, reference: 100) : nil
        return WatchEntry(symbol: symbol, quote: quote, status: symbol.venue == .coinbase ? .live : .needsCredentials)
    }

    private func state() -> ChartState {
        ChartState(symbol: shownSymbol, interval: shownInterval, overlays: [
            OverlayState(name: "ema20", enabled: true),
            OverlayState(name: "ema50", enabled: false),
            OverlayState(name: "vwap", enabled: false),
            OverlayState(name: "volume", enabled: true),
            OverlayState(name: "rsi14", enabled: false),
        ])
    }
}

struct ToolSample {
    let arguments: ToolJSON
    let hostCall: String
    let marker: String
}

enum ToolSamples {
    static let all: [ToolName: ToolSample] = [
        .getWatchlist: ToolSample(arguments: .null, hostCall: "watchlistReport", marker: "watchlist: 2 symbols"),
        .getQuote: ToolSample(arguments: ["symbol": "COINBASE:BTC-USD"], hostCall: "quote", marker: "price: 102"),
        .getBars: ToolSample(arguments: ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 3], hostCall: "bars", marker: "bars: 3 order: oldest first"),
        .getIndicators: ToolSample(arguments: ["symbol": "COINBASE:BTC-USD", "interval": "1h"], hostCall: "bars", marker: "last_close: 400"),
        .getChartState: ToolSample(arguments: [:], hostCall: "chartState", marker: "overlays: ema20=on"),
        .showChart: ToolSample(arguments: ["symbol": "COINBASE:ETH-USD", "interval": "15m"], hostCall: "showChart", marker: "Now showing COINBASE:ETH-USD at 15m."),
        .listAlerts: ToolSample(arguments: [:], hostCall: "alertRules", marker: "id,symbol,direction,price,state"),
        .createAlert: ToolSample(arguments: ["symbol": "COINBASE:BTC-USD", "direction": "above", "price": 110], hostCall: "createAlert", marker: "Created alert"),
        .deleteAlert: ToolSample(arguments: ["id": .string(SyntheticHost.seededAlert.uuidString)], hostCall: "deleteAlert", marker: "Deleted alert 00000000-0000-0000-0000-0000000000A1"),
    ]
}

func shortSocketPath() -> String {
    FileManager.default.temporaryDirectory.appendingPathComponent("nv-\(UUID().uuidString.prefix(8).lowercased()).sock").path
}
