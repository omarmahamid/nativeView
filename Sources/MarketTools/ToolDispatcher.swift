import Foundation
import MarketCore

public struct ToolDispatcher: Sendable {
    private let host: any MarketToolHost

    public init(host: any MarketToolHost) {
        self.host = host
    }

    public func respond(toLine line: Data) async -> Data {
        let response: ToolResponse
        if let request = try? ToolRequest(line: line) {
            response = await handle(request)
        } else {
            response = .error("Malformed request. Expected one JSON object with tool and arguments.")
        }
        return (try? response.line()) ?? Data("{\"ok\":false,\"text\":\"Could not encode the response.\"}\n".utf8)
    }

    public func handle(_ request: ToolRequest) async -> ToolResponse {
        guard let tool = ToolName(rawValue: request.tool) else {
            let known = ToolName.allCases.map(\.rawValue).joined(separator: ", ")
            return .error("Unknown tool '\(request.tool)'. Available tools: \(known).")
        }
        do {
            return .ok(try await run(tool, try ToolArguments(request.arguments)))
        } catch {
            return .error(Self.message(for: error))
        }
    }

    private func run(_ tool: ToolName, _ arguments: ToolArguments) async throws -> String {
        switch tool {
        case .getWatchlist:
            return ToolFormat.watchlist(try await host.watchlistReport())
        case .getQuote:
            let symbol = try arguments.symbol()
            guard let entry = try await host.quote(for: symbol) else { return ToolFormat.notOnWatchlist(symbol) }
            return ToolFormat.quote(entry)
        case .getBars:
            return try await bars(arguments)
        case .getIndicators:
            return try await indicators(arguments)
        case .getChartState:
            return ToolFormat.chartState(try await host.chartState())
        case .showChart:
            return ToolFormat.chartShown(try await host.showChart(try arguments.symbol(), interval: try arguments.optionalInterval()))
        case .listAlerts:
            return ToolFormat.alerts(try await host.alertRules())
        case .createAlert:
            let rule = try await host.createAlert(symbol: try arguments.symbol(), direction: try arguments.direction(), price: try arguments.price())
            return ToolFormat.created(rule)
        case .deleteAlert:
            let id = try arguments.identifier()
            guard let rule = try await host.deleteAlert(id: id) else { throw ToolFailure("No alert with id \(id.uuidString). Use list_alerts to see current ids.") }
            return ToolFormat.deleted(rule)
        }
    }

    private func bars(_ arguments: ToolArguments) async throws -> String {
        let symbol = try arguments.symbol()
        let interval = try arguments.requiredInterval()
        let limit = try arguments.limit()
        let indicators = try arguments.flag(.includeIndicators, defaultValue: false)
        let series = try await series(symbol, interval, count: indicators ? ToolLimits.indicatorBars : limit)
        return ToolFormat.bars(symbol: symbol, interval: interval, series: series, last: limit, indicators: indicators)
    }

    private func indicators(_ arguments: ToolArguments) async throws -> String {
        let symbol = try arguments.symbol()
        let interval = try arguments.requiredInterval()
        let series = try await series(symbol, interval, count: ToolLimits.indicatorBars)
        guard let text = ToolFormat.indicators(symbol: symbol, interval: interval, series: series) else {
            throw ToolFailure("No bars returned for \(symbol.id) at \(interval.rawValue).")
        }
        return text
    }

    private func series(_ symbol: Symbol, _ interval: BarInterval, count: Int) async throws -> ChartSeries {
        let bars = try await host.bars(for: symbol, interval: interval, limit: count)
        guard !bars.isEmpty else { throw ToolFailure("No bars returned for \(symbol.id) at \(interval.rawValue).") }
        return ChartSeries(bars: Array(bars.sorted { $0.time < $1.time }.suffix(count)), interval: interval)
    }

    private static func message(for error: any Error) -> String {
        switch error {
        case let failure as ToolFailure: failure.message
        case FeedError.missingCredentials: "This venue needs an Alpaca API key. Ask the user to add one in nativeView Settings."
        case let feed as FeedError: feed.message
        case is CancellationError: "The request was cancelled."
        default: "Tool failed: \(error.localizedDescription)"
        }
    }
}
