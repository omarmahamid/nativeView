import AgentClient
import Foundation
import MarketCore

enum ExportChecks {
    static func series(count: Int = 60) -> ChartSeries {
        let bars = (0..<count).map { index in
            StateChecks.bar(Double(index) * 300, open: 100 + Double(index), high: 102 + Double(index), low: 99 + Double(index), close: 101 + Double(index), volume: 10)
        }
        return ChartSeries(bars: bars, interval: .m5)
    }

    static let quote = Quote(symbol: StateChecks.btc, price: 161, time: StateChecks.origin, reference: 157.84313725490196)

    static let all: [Check] = [
        Check(name: "Chart CSV has the documented header, one row per bar and empty warm-up cells") {
            let lines = ChartExport.csv(series()).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            try expectEqual(lines.count, 62)
            try expectEqual(lines[0], "time_utc,open,high,low,close,volume,ema20,ema50,vwap,rsi14,bb_upper,bb_mid,bb_lower,macd,macd_signal,macd_hist")
            try expectEqual(lines[61], "")
            let first = lines[1].split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            try expectEqual(first.count, 16)
            try expectEqual(Array(first[0..<6]), ["2023-11-15T00:00:00Z", "100", "102", "99", "101", "10"])
            try expectEqual(first[6], "")
            try expectEqual(first[7], "")
            try expect(!first[8].isEmpty, "vwap present from the first bar")
            try expectEqual(first[9], "")
            let row20 = lines[20].split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            try expect(!row20[6].isEmpty, "ema20 starts at the 20th bar")
            try expectEqual(row20[7], "")
            let last = lines[60].split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            try expect(last.allSatisfy { !$0.isEmpty }, "all columns filled once warmed up")
            try expectEqual(last[0], "2023-11-15T04:55:00Z")
        },
        Check(name: "Chart summary carries symbol, range, last values and the last 30 bars") {
            let text = ChartExport.summary(symbol: StateChecks.btc, interval: .m5, series: series(), quote: quote, csvPath: "/tmp/x/COINBASE_BTC-USD_5m.csv")
            for expected in [
                "Chart: COINBASE:BTC-USD, interval 5m",
                "Bars: 60 from 2023-11-15T00:00:00Z to 2023-11-15T04:55:00Z",
                "Last close: 160",
                "24h change: +2.00%",
                "Full data: /tmp/x/COINBASE_BTC-USD_5m.csv",
                "Last 30 bars:",
                ChartExport.header,
            ] {
                try expect(text.contains(expected), "missing \(expected) in\n\(text)")
            }
            let ema20Line = text.split(separator: "\n").first { $0.hasPrefix("EMA20: ") }
            try expect(ema20Line.map { $0.count > "EMA20: ".count } ?? false, "ema20 value present")
            let rows = text.split(separator: "\n").filter { $0.hasPrefix("2023-") }
            try expectEqual(rows.count, 30)
            try expect(rows.first?.hasPrefix("2023-11-15T02:30:00Z") == true, "window starts 30 bars from the end")
            let bare = ChartExport.summary(symbol: StateChecks.btc, interval: .m5, series: ChartSeries.empty, quote: nil, csvPath: nil)
            try expect(bare.contains("No bars"), "empty series is explained")
            let short = ChartExport.summary(symbol: StateChecks.btc, interval: .m5, series: series(count: 5), quote: nil, csvPath: nil)
            try expect(short.contains("24h change: unavailable") && short.contains("Last 5 bars:"), "short series and missing quote")
        },
        Check(name: "Chart file names follow VENUE_TICKER_interval") {
            try expectEqual(ChartExport.fileName(symbol: StateChecks.btc, interval: .m5), "COINBASE_BTC-USD_5m.csv")
            try expectEqual(ChartExport.fileName(symbol: Symbol(venue: .usEquity, ticker: "brk.b"), interval: .d1), "US_BRK.B_1d.csv")
            try expectEqual(ChartExport.fileName(symbol: Symbol(venue: .usEquity, ticker: "A/B C"), interval: .h1), "US_A_B_C_1h.csv")
        },
        Check(name: "Prompt blocks embed the summary only when the agent accepts embedded context") {
            let attachment = PromptAttachment(name: "c.csv", summary: "SUMMARY", fileURL: URL(fileURLWithPath: "/tmp/charts/c.csv"))
            let embedded = AgentPrompt.blocks(text: "hi", attachment: attachment, embeddedContext: true)
            try expectEqual(embedded.count, 3)
            try expectEqual(embedded[0], .text("hi"))
            guard case .resource(let resource) = embedded[1], case .resourceLink(let link) = embedded[2] else { throw CheckFailure(description: "resource then link") }
            try expectEqual(resource.text, "SUMMARY")
            try expectEqual(link.uri, "file:///tmp/charts/c.csv")
            let plain = AgentPrompt.blocks(text: "hi", attachment: attachment, embeddedContext: false)
            try expectEqual(plain.prefix(2).map { $0 }, [.text("hi"), .text("SUMMARY")])
            try expectEqual(AgentPrompt.blocks(text: "hi", attachment: nil, embeddedContext: true), [.text("hi")])
        },
        Check(name: "Market snapshot lists every watchlist symbol and feed status as JSON") {
            let ethQuote = Quote(symbol: StateChecks.eth, price: 2000, time: StateChecks.origin, reference: 1000)
            let snapshot = MarketSnapshot.make(
                generatedAt: StateChecks.origin,
                selection: (StateChecks.btc, .m5),
                watchlist: [StateChecks.btc, StateChecks.eth],
                quotes: [StateChecks.eth: ethQuote],
                statuses: [.coinbase: .live, .usEquity: .needsCredentials],
                chartCSV: "/tmp/c.csv"
            )
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode(MarketSnapshot.self, from: try snapshot.json())
            try expectEqual(decoded, snapshot)
            try expectEqual(decoded.selected, MarketSnapshot.Selection(symbol: "COINBASE:BTC-USD", interval: "5m"))
            try expectEqual(decoded.quotes.map(\.symbol), ["COINBASE:BTC-USD", "COINBASE:ETH-USD"])
            try expectEqual(decoded.quotes[0].price, nil)
            try expectEqual(decoded.quotes[1].changeFraction, 1.0)
            try expectEqual(decoded.feeds, ["COINBASE": "live", "US": "needs_credentials"])
            let text = String(decoding: try snapshot.json(), as: UTF8.self)
            try expect(text.contains("\"generatedAt\" : \"2023-11-15T00:00:00Z\""), "iso8601 generation time")
        },
        Check(name: "Agent workspace writes the guide once, keeps edits and prunes stale charts") {
            let root = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: root) }
            let workspace = AgentWorkspace(root: root.appendingPathComponent("agent-workspace"))
            try workspace.prepare()
            let guide = try String(contentsOf: workspace.guideFile, encoding: .utf8)
            for expected in ["time_utc", "ema20", "every time", "investment advice", "market.json", "Coinbase", "Alpaca"] {
                try expect(guide.contains(expected), "guide mentions \(expected)")
            }
            try Data("my own notes".utf8).write(to: workspace.guideFile)
            try workspace.prepare()
            try expectEqual(try String(contentsOf: workspace.guideFile, encoding: .utf8), "my own notes")
            try workspace.writeChart("a\n", fileName: "COINBASE_BTC-USD_5m.csv")
            try workspace.writeChart("b\n", fileName: "COINBASE_ETH-USD_1h.csv")
            let files = try FileManager.default.contentsOfDirectory(atPath: workspace.chartsDirectory.path)
            try expectEqual(files, ["COINBASE_ETH-USD_1h.csv"])
            try workspace.writeMarket(MarketSnapshot.make(generatedAt: StateChecks.origin, selection: nil, watchlist: [], quotes: [:], statuses: [:], chartCSV: nil))
            try expect(FileManager.default.fileExists(atPath: workspace.marketFile.path), "market.json written")
        },
    ]
}
