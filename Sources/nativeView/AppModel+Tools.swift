import AppKit
import Foundation
import MarketCore
import MarketTools

extension AppModel: MarketToolHost {
    func startToolServer() {
        guard toolServer == nil else { return }
        let server = ToolSocketServer(path: ToolSocketPath.resolved(), host: self)
        do {
            try server.start()
        } catch {
            FileHandle.standardError.write(Data("nativeView: tool server did not start: \(error)\n".utf8))
            return
        }
        toolServer = server
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            server.stop()
        }
    }

    func watchlistReport() async throws -> WatchlistReport {
        WatchlistReport(
            entries: watchlist.map(entry),
            feeds: Dictionary(uniqueKeysWithValues: Venue.allCases.map { ($0, store.status(for: $0)) })
        )
    }

    func quote(for symbol: Symbol) async throws -> WatchEntry? {
        watchlist.contains(symbol) ? entry(for: symbol) : nil
    }

    func bars(for symbol: Symbol, interval: BarInterval, limit: Int) async throws -> [Bar] {
        let fetched = try await feed(for: symbol.venue).bars(ticker: symbol.ticker, interval: interval, limit: limit)
        try? await cache?.upsert(fetched, symbol: symbol, interval: interval)
        return fetched
    }

    func chartState() async throws -> ChartState {
        currentChartState()
    }

    func showChart(_ symbol: Symbol, interval: BarInterval?) async throws -> ChartShown {
        let added = !watchlist.contains(symbol)
        if added { try await confirmExists(symbol) }
        addSymbol(symbol)
        if let interval { self.interval = interval }
        return ChartShown(state: currentChartState(), addedToWatchlist: added)
    }

    func alertRules() async throws -> [AlertRule] {
        alerts
    }

    func createAlert(symbol: Symbol, direction: AlertDirection, price: Double) async throws -> AlertRule {
        guard watchlist.contains(symbol) else {
            throw ToolFailure("\(symbol.id) is not on the watchlist, so its price is not tracked and the alert could never fire. Use show_chart to add it first.")
        }
        addAlert(symbol: symbol, direction: direction, price: price)
        guard let rule = alerts.last else { throw ToolFailure("The alert could not be stored.") }
        return rule
    }

    func deleteAlert(id: UUID) async throws -> AlertRule? {
        guard let rule = alerts.first(where: { $0.id == id }) else { return nil }
        removeAlert(id)
        return rule
    }

    private func entry(for symbol: Symbol) -> WatchEntry {
        WatchEntry(symbol: symbol, quote: store.quote(for: symbol), status: store.status(for: symbol.venue))
    }

    private func currentChartState() -> ChartState {
        ChartState(
            symbol: selection,
            interval: interval,
            overlays: Indicator.allCases.map { OverlayState(name: $0.spec.toolName, enabled: chart.viewport.indicators.contains($0)) }
        )
    }

    private func confirmExists(_ symbol: Symbol) async throws {
        do {
            let bars = try await feed(for: symbol.venue).bars(ticker: symbol.ticker, interval: .d1, limit: 1)
            guard !bars.isEmpty else { throw ToolFailure("\(symbol.id) returned no data, so it was not added. Check the ticker.") }
        } catch FeedError.missingCredentials {
            return
        } catch let failure as ToolFailure {
            throw failure
        } catch {
            let reason = (error as? FeedError)?.message ?? error.localizedDescription
            throw ToolFailure("Could not load \(symbol.id), so it was not added: \(reason)")
        }
    }
}
