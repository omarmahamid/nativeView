import Foundation
import MarketCore
import MarketTools

enum ToolDispatcherChecks {
    static func call(_ host: SyntheticHost, _ tool: String, _ arguments: ToolJSON = .null) async -> ToolResponse {
        await ToolDispatcher(host: host).handle(ToolRequest(tool: tool, arguments: arguments))
    }

    static func expectOK(_ response: ToolResponse, contains expected: [String], line: Int = #line) throws -> String {
        guard case .ok(let text) = response else { throw CheckFailure(description: "expected ok, got \(response) (line \(line))") }
        for fragment in expected {
            try expect(text.contains(fragment), "missing '\(fragment)' in\n\(text) (line \(line))", line: line)
        }
        return text
    }

    static func expectRejected(_ tool: String, _ arguments: ToolJSON, _ fragment: String, line: Int = #line) async throws {
        let host = SyntheticHost()
        let response = await call(host, tool, arguments)
        guard case .error(let text) = response else { throw CheckFailure(description: "\(tool) \(arguments) should fail, got \(response) (line \(line))") }
        try expect(text.contains(fragment), "\(tool) error '\(text)' should contain '\(fragment)' (line \(line))", line: line)
        let reached = await host.calls
        try expect(reached.isEmpty, "\(tool) reached the host with \(reached) (line \(line))", line: line)
    }

    static let all: [Check] = [
        Check(name: "Tool registry lists nine unique tools with schemas and the right read-only flags") {
            try expectEqual(ToolRegistry.all.count, 9)
            try expectEqual(Set(ToolRegistry.all.map(\.name)), Set(ToolName.allCases))
            try expectEqual(Set(ToolRegistry.all.map(\.name.rawValue)).count, 9)
            try expectEqual(Set(ToolRegistry.all.filter { !$0.readOnly }.map(\.name)), [.showChart, .createAlert, .deleteAlert])
            for spec in ToolRegistry.all {
                try expect(!spec.description.isEmpty, "\(spec.name) has a description")
                try expectEqual(spec.inputSchema["type"], "object")
                let properties = try require(spec.inputSchema["properties"]?.objectValue, "properties of \(spec.name)")
                try expectEqual(Set(properties.keys), Set(spec.parameters.map(\.name.rawValue)))
                guard case .array(let required)? = spec.inputSchema["required"] else { throw CheckFailure(description: "required array of \(spec.name)") }
                try expectEqual(Set(required.compactMap(\.stringValue)), Set(spec.parameters.filter(\.required).map(\.name.rawValue)))
            }
            let bars = ToolName.getBars.spec.inputSchema["properties"]
            try expectEqual(bars?["limit"]?["minimum"], 1)
            try expectEqual(bars?["limit"]?["maximum"], 300)
            try expectEqual(bars?["limit"]?["default"], 120)
            try expectEqual(bars?["interval"]?["enum"], ["1m", "5m", "15m", "1h", "1d"])
            try expectEqual(ToolName.createAlert.spec.inputSchema["properties"]?["direction"]?["enum"], ["above", "below"])
        },
        Check(name: "Registry and dispatcher cover exactly the same tools") {
            try expectEqual(Set(ToolSamples.all.keys), Set(ToolName.allCases))
            let host = SyntheticHost()
            for spec in ToolRegistry.all {
                let sample = try require(ToolSamples.all[spec.name], "sample for \(spec.name)")
                let before = await host.calls.count
                let text = try expectOK(await call(host, spec.name.rawValue, sample.arguments), contains: [sample.marker])
                try expect(!text.isEmpty, "\(spec.name) answered")
                let added = await host.calls.dropFirst(before)
                try expect(added.contains { $0 == sample.hostCall || $0.hasPrefix("\(sample.hostCall):") }, "\(spec.name) reached host.\(sample.hostCall), saw \(Array(added))")
            }
            try expectEqual(await host.callNames(), Set(ToolSamples.all.values.map(\.hostCall)))
        },
        Check(name: "get_watchlist and get_quote report prices, feed status and the not-on-watchlist case") {
            let host = SyntheticHost()
            let list = try expectOK(await call(host, "get_watchlist"), contains: [
                "feed COINBASE: live", "feed US: needs_credentials",
                "symbol,price,quote_time_utc,change_fraction",
                "COINBASE:BTC-USD,102,2023-11-15T00:00:00Z,0.02",
                "COINBASE:ETH-USD,,,",
            ])
            try expect(!list.contains("1.0E"), "numbers are unformatted")
            _ = try expectOK(await call(host, "get_quote", ["symbol": "coinbase:btc-usd"]), contains: ["symbol: COINBASE:BTC-USD", "price: 102", "quote_time_utc: 2023-11-15T00:00:00Z", "change_fraction: 0.02", "feed_status: live"])
            _ = try expectOK(await call(host, "get_quote", ["symbol": "COINBASE:ETH-USD"]), contains: ["price: unavailable", "feed_status: live"])
            _ = try expectOK(await call(host, "get_quote", ["symbol": "COINBASE:SOL-USD"]), contains: ["COINBASE:SOL-USD is not on the watchlist", "no live quote"])
            _ = try expectOK(await call(host, "get_watchlist", ["ignored": true]), contains: ["watchlist: 2 symbols"])
        },
        Check(name: "get_bars returns ascending CSV, honors limit, and fetches warm-up bars for indicators") {
            let host = SyntheticHost()
            let plain = try expectOK(await call(host, "get_bars", ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 3]), contains: ["symbol: COINBASE:BTC-USD interval: 5m bars: 3 order: oldest first"])
            let lines = plain.split(separator: "\n").map(String.init)
            try expectEqual(lines.count, 5)
            try expectEqual(lines[1], ChartExport.barHeader)
            try expectEqual(lines[2], "\(ChartExport.timestamp(StateChecks.origin.addingTimeInterval(297 * 300))),397,399,396,398,10")
            try expect(lines[4].hasSuffix(",399,401,398,400,10"), "last row is the newest bar")
            try expectEqual(await host.calls, ["bars:COINBASE:BTC-USD:5m:3"])
            let rich = try expectOK(await call(host, "get_bars", ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 2, "include_indicators": true]), contains: ["bars: 2"])
            let richLines = rich.split(separator: "\n").map(String.init)
            try expectEqual(richLines.count, 4)
            try expectEqual(richLines[1], ChartExport.header)
            let cells = richLines[3].split(separator: ",", omittingEmptySubsequences: false)
            try expectEqual(cells.count, ChartExport.header.split(separator: ",").count)
            try expect(cells.allSatisfy { !$0.isEmpty }, "indicators are warmed up even for a short limit: \(richLines[3])")
            try expectEqual(await host.calls.last, "bars:COINBASE:BTC-USD:5m:300")
            let defaults = try expectOK(await call(host, "get_bars", ["symbol": "US:MSFT", "interval": "1d"]), contains: ["bars: 120"])
            try expectEqual(defaults.split(separator: "\n").count, 122)
            let maximum = try expectOK(await call(host, "get_bars", ["symbol": "COINBASE:ETH-USD", "interval": "1m", "limit": 300]), contains: ["bars: 300"])
            try expectEqual(maximum.split(separator: "\n").count, 302)
        },
        Check(name: "get_indicators reports the latest values over the loaded bars") {
            let host = SyntheticHost()
            let text = try expectOK(await call(host, "get_indicators", ["symbol": "COINBASE:BTC-USD", "interval": "5m"]), contains: [
                "symbol: COINBASE:BTC-USD", "interval: 5m", "bars_loaded: 300", "last_close: 400", "period_high: 401", "period_low: 99", "rsi14: 100",
            ])
            let series = ChartSeries(bars: SyntheticHost.bars(count: 300, interval: .m5), interval: .m5)
            let closes = series.bars.map(\.close)
            let expectedEMA20 = ExportNumber.text(try require(try require(Indicators.ema(closes, period: 20).last, "ema20 last"), "ema20 warmed"))
            let expectedEMA50 = ExportNumber.text(try require(try require(Indicators.ema(closes, period: 50).last, "ema50 last"), "ema50 warmed"))
            let expectedVWAP = ExportNumber.text(try require(try require(series.vwap.last, "vwap last"), "vwap warmed"))
            for expected in ["ema20: \(expectedEMA20)", "ema50: \(expectedEMA50)", "vwap: \(expectedVWAP)", "period_change_percent: \(ExportNumber.text((400.0 - 101.0) / 101.0 * 100))"] {
                try expect(text.contains(expected), "missing \(expected) in\n\(text)")
            }
            try expectEqual(await host.calls, ["bars:COINBASE:BTC-USD:5m:300"])
        },
        Check(name: "Chart tools show the state, switch it, and add an unknown symbol to the watchlist") {
            let host = SyntheticHost()
            _ = try expectOK(await call(host, "get_chart_state"), contains: ["symbol: COINBASE:BTC-USD", "interval: 5m", "overlays: ema20=on ema50=off vwap=off rsi14=off bollinger=off macd=off volume=on"])
            let switched = try expectOK(await call(host, "show_chart", ["symbol": "COINBASE:ETH-USD", "interval": "1h"]), contains: ["Now showing COINBASE:ETH-USD at 1h.", "symbol: COINBASE:ETH-USD", "interval: 1h"])
            try expect(!switched.contains("Added"), "ETH was already on the watchlist")
            _ = try expectOK(await call(host, "show_chart", ["symbol": "COINBASE:SOL-USD"]), contains: ["Now showing COINBASE:SOL-USD at 1h.", "Added COINBASE:SOL-USD to the watchlist."])
            _ = try expectOK(await call(host, "get_chart_state"), contains: ["symbol: COINBASE:SOL-USD", "interval: 1h"])
            _ = try expectOK(await call(host, "get_quote", ["symbol": "COINBASE:SOL-USD"]), contains: ["price: unavailable"])
        },
        Check(name: "Alert tools list, create, reject unwatched symbols, delete and report a missing id") {
            let host = SyntheticHost()
            let listed = try expectOK(await call(host, "list_alerts"), contains: [
                "id,symbol,direction,price,state",
                "00000000-0000-0000-0000-0000000000A1,COINBASE:BTC-USD,below,90,armed",
                "COINBASE:ETH-USD,above,5000,fired:2023-11-15T00:00:00Z",
            ])
            try expectEqual(listed.split(separator: "\n").count, 3)
            let created = try expectOK(await call(host, "create_alert", ["symbol": "COINBASE:ETH-USD", "direction": "BELOW", "price": 1234.5]), contains: ["Created alert", "COINBASE:ETH-USD below 1234.5"])
            let newID = try require(created.split(separator: " ").dropFirst(2).first.map { String($0.dropLast()) }, "new alert id")
            _ = try expectOK(await call(host, "list_alerts"), contains: [newID])
            guard case .error(let rejected) = await call(host, "create_alert", ["symbol": "COINBASE:SOL-USD", "direction": "above", "price": 1]) else { throw CheckFailure(description: "unwatched symbol must be rejected") }
            try expect(rejected.contains("not on the watchlist"), rejected)
            _ = try expectOK(await call(host, "delete_alert", ["id": .string(newID.lowercased())]), contains: ["Deleted alert", "COINBASE:ETH-USD below 1234.5"])
            guard case .error(let missing) = await call(host, "delete_alert", ["id": .string(newID)]) else { throw CheckFailure(description: "second delete must fail") }
            try expect(missing.contains("No alert with id"), missing)
            let empty = SyntheticHost(seedAlerts: false)
            try expectEqual(await call(empty, "list_alerts"), .ok("No alerts."))
        },
        Check(name: "Invalid, missing and out-of-range arguments are rejected with a clear message before the host runs") {
            let btc: ToolJSON = "COINBASE:BTC-USD"
            let longTicker = ToolJSON.string("COINBASE:" + String(repeating: "A", count: 20))
            for tool in ["get_quote", "get_bars", "get_indicators", "show_chart", "create_alert"] {
                try await expectRejected(tool, [:], "Missing required argument 'symbol'")
                try await expectRejected(tool, ["symbol": 5], "Argument 'symbol' must be a string")
                try await expectRejected(tool, ["symbol": "BTC-USD"], "Invalid symbol 'BTC-USD'")
                try await expectRejected(tool, ["symbol": "KRAKEN:BTC"], "Invalid symbol 'KRAKEN:BTC'")
                try await expectRejected(tool, ["symbol": "COINBASE:"], "Invalid symbol")
                try await expectRejected(tool, ["symbol": "COINBASE:BTC USD"], "Invalid symbol")
                try await expectRejected(tool, ["symbol": "COINBASE:BTC/USD"], "Invalid symbol")
                try await expectRejected(tool, ["symbol": longTicker], "Invalid symbol")
                try await expectRejected(tool, ["symbol": ["a"]], "Argument 'symbol' must be a string")
            }
            try await expectRejected("get_quote", [1, 2], "Arguments must be a JSON object")
            try await expectRejected("get_quote", "COINBASE:BTC-USD", "Arguments must be a JSON object")
            try await expectRejected("get_bars", ["symbol": btc], "Missing required argument 'interval'")
            try await expectRejected("get_bars", ["symbol": btc, "interval": "2m"], "Invalid interval '2m'. Use one of 1m, 5m, 15m, 1h, 1d")
            try await expectRejected("get_bars", ["symbol": btc, "interval": 5], "Argument 'interval' must be a string")
            for limit: ToolJSON in [0, 301, -1, 1.5, "10", true, 1000000] {
                try await expectRejected("get_bars", ["symbol": btc, "interval": "5m", "limit": limit], "Argument 'limit' must be an integer from 1 to 300")
            }
            try await expectRejected("get_bars", ["symbol": btc, "interval": "5m", "include_indicators": "yes"], "Argument 'include_indicators' must be true or false")
            try await expectRejected("get_indicators", ["symbol": btc], "Missing required argument 'interval'")
            try await expectRejected("get_indicators", ["symbol": btc, "interval": "1w"], "Invalid interval '1w'")
            try await expectRejected("show_chart", ["symbol": btc, "interval": 7], "Argument 'interval' must be a string")
            try await expectRejected("show_chart", ["symbol": btc, "interval": "3m"], "Invalid interval '3m'")
            try await expectRejected("create_alert", ["symbol": btc, "price": 1], "Missing required argument 'direction'")
            try await expectRejected("create_alert", ["symbol": btc, "direction": "sideways", "price": 1], "Invalid direction 'sideways'. Use above or below")
            try await expectRejected("create_alert", ["symbol": btc, "direction": "above"], "Missing required argument 'price'")
            for price: ToolJSON in [0, -5, "100", true] {
                try await expectRejected("create_alert", ["symbol": btc, "direction": "above", "price": price], "Argument 'price' must be a number greater than zero")
            }
            try await expectRejected("delete_alert", [:], "Missing required argument 'id'")
            try await expectRejected("delete_alert", ["id": "abc"], "Invalid alert id 'abc'")
            try await expectRejected("delete_alert", ["id": 3], "Argument 'id' must be a string")
        },
        Check(name: "Unknown tools and host failures come back as readable errors, never a crash") {
            let host = SyntheticHost()
            guard case .error(let unknown) = await call(host, "frobnicate", [:]) else { throw CheckFailure(description: "unknown tool must fail") }
            try expect(unknown.contains("Unknown tool 'frobnicate'"), unknown)
            for name in ToolName.allCases { try expect(unknown.contains(name.rawValue), "lists \(name.rawValue)") }
            guard case .error(let credentials) = await call(host, "get_bars", ["symbol": "US:AAPL", "interval": "1d"]) else { throw CheckFailure(description: "missing credentials must fail") }
            try expect(credentials.contains("Alpaca API key") && credentials.contains("Settings"), credentials)
            guard case .error(let rejected) = await call(host, "get_bars", ["symbol": "COINBASE:FAIL-USD", "interval": "1d"]) else { throw CheckFailure(description: "feed failure must fail") }
            try expectEqual(rejected, "Rejected: unknown product")
            guard case .error(let empty) = await call(host, "get_bars", ["symbol": "COINBASE:EMPTY-USD", "interval": "1d"]) else { throw CheckFailure(description: "empty bars must fail") }
            try expect(empty.contains("No bars returned for COINBASE:EMPTY-USD at 1d"), empty)
            guard case .error(let noIndicators) = await call(host, "get_indicators", ["symbol": "COINBASE:EMPTY-USD", "interval": "1d"]) else { throw CheckFailure(description: "empty indicators must fail") }
            try expect(noIndicators.contains("No bars returned"), noIndicators)
            let garbage = try ToolResponse(line: await ToolDispatcher(host: host).respond(toLine: Data("{not json".utf8)))
            try expect(garbage.isError && garbage.text.contains("Malformed request"), "\(garbage)")
            let wrongShape = try ToolResponse(line: await ToolDispatcher(host: host).respond(toLine: Data("[1,2,3]".utf8)))
            try expect(wrongShape.isError, "\(wrongShape)")
        },
        Check(name: "Wire format round trips one JSON object per line") {
            let request = ToolRequest(tool: "get_bars", arguments: ["symbol": "US:AAPL", "limit": 5, "include_indicators": false, "nested": ["a": [1, nil]]])
            let line = try request.line()
            try expectEqual(line.last, UInt8(ascii: "\n"))
            try expectEqual(line.filter { $0 == UInt8(ascii: "\n") }.count, 1)
            try expectEqual(try ToolRequest(line: line), request)
            for response in [ToolResponse.ok("two\nlines"), .error("bad")] {
                let encoded = try response.line()
                try expectEqual(encoded.filter { $0 == UInt8(ascii: "\n") }.count, 1)
                try expectEqual(try ToolResponse(line: encoded), response)
            }
            try expectEqual(try ToolRequest(line: Data(#"{"tool":"get_watchlist"}"#.utf8)).arguments, .null)
        },
    ]
}
