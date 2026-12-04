import Foundation
import MarketCore
import MarketTools

enum IndicatorBandChecks {
    static let all: [Check] = [
        Check(name: "Bollinger Bands period 3 use the population deviation around the simple average") {
            let bands = Indicators.bollinger([1, 2, 3, 4, 5, 6], period: 3, deviations: 2)
            try expect(bands.upper[0] == nil && bands.middle[1] == nil && bands.lower[1] == nil, "warm-up is nil")
            let spread = 2 * (2.0 / 3.0).squareRoot()
            try expectClose(bands.middle[2], 2)
            try expectClose(bands.upper[2], 2 + spread)
            try expectClose(bands.lower[2], 2 - spread)
            try expectClose(bands.middle[5], 5)
            try expectClose(bands.upper[5], 5 + spread)
        },
        Check(name: "Bollinger Bands of a flat series collapse onto the average and defaults are 20 and 2") {
            let flat = Indicators.bollinger([Double](repeating: 7, count: 25))
            try expect(flat.middle[18] == nil && flat.middle[19] != nil, "first value at the 20th bar")
            try expectClose(flat.upper[24], 7)
            try expectClose(flat.lower[24], 7)
            let values = (0..<30).map { Double($0 % 7) }
            let bands = Indicators.bollinger(values)
            let window = values[10..<30]
            let mean = window.reduce(0, +) / 20
            let deviation = (window.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / 20).squareRoot()
            try expectClose(bands.upper[29], mean + 2 * deviation)
            try expectClose(bands.lower[29], mean - 2 * deviation)
            try expect(Indicators.bollinger([1, 2], period: 20).upper.allSatisfy { $0 == nil }, "too few values")
        },
        Check(name: "MACD with periods 2, 3 and 2 matches hand-computed line, signal and histogram") {
            let result = Indicators.macd([1, 3, 2, 5, 4, 8], fast: 2, slow: 3, signal: 2)
            try expect(result.line[0] == nil && result.line[1] == nil, "line warms up with the slow average")
            try expectClose(result.line[2], 0)
            try expectClose(result.line[3], 0.5)
            try expectClose(result.line[4], 0.25)
            try expectClose(result.line[5], 0.791667, tolerance: 1e-5)
            try expect(result.signal[2] == nil, "signal needs its own warm-up")
            try expectClose(result.signal[3], 0.25)
            try expectClose(result.signal[4], 0.25)
            try expectClose(result.signal[5], 0.611111, tolerance: 1e-5)
            try expectClose(result.histogram[3], 0.25)
            try expectClose(result.histogram[4], 0)
            try expectClose(result.histogram[5], 0.180556, tolerance: 1e-5)
        },
        Check(name: "MACD defaults warm up at bars 26 and 34 and a rising series stays positive") {
            let values = (0..<60).map { Double($0) }
            let result = Indicators.macd(values)
            try expect(result.line[24] == nil && result.line[25] != nil, "line from the 26th bar")
            try expect(result.signal[32] == nil && result.signal[33] != nil, "signal from the 34th bar")
            try expectClose(result.line[40], 7)
            try expect(result.histogram[59] != nil, "histogram present")
            try expect(Indicators.macd([1, 2, 3], fast: 5, slow: 3).line.allSatisfy { $0 == nil }, "invalid periods give nothing")
        },
        Check(name: "The indicator table drives the export header, the rows, the summary and the tool output") {
            let series = ExportChecks.series(count: 80)
            let columns = Indicator.columns.map(\.header)
            try expectEqual(columns, ["ema20", "ema50", "vwap", "rsi14", "bb_upper", "bb_mid", "bb_lower", "macd", "macd_signal", "macd_hist"])
            try expectEqual(Set(columns).count, columns.count)
            try expectEqual(ChartExport.header, ChartExport.barHeader + "," + columns.joined(separator: ","))
            let lines = ChartExport.csv(series).split(separator: "\n").map(String.init)
            try expect(lines.allSatisfy { $0.split(separator: ",", omittingEmptySubsequences: false).count == 6 + columns.count }, "every row has every column")
            let last = lines[lines.count - 1].split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            for (offset, column) in Indicator.columns.enumerated() {
                let expected = try require(series.value(column, at: 79), "\(column.header) warmed up")
                try expectEqual(last[6 + offset], ExportNumber.text(expected))
                try expectEqual(series.values(column).count, 80)
            }
            let summary = ChartExport.summary(symbol: StateChecks.btc, interval: .m5, series: series, quote: nil, csvPath: nil)
            for column in columns { try expect(summary.contains("\(column.uppercased()): "), "summary lacks \(column)") }
            let host = SyntheticHost()
            let tool = ChartSeries(bars: SyntheticHost.bars(count: 300, interval: .m5), interval: .m5)
            let text = try ToolDispatcherChecks.expectOK(await ToolDispatcherChecks.call(host, "get_indicators", ["symbol": "COINBASE:BTC-USD", "interval": "5m"]), contains: [])
            for column in Indicator.columns {
                let expected = try require(tool.value(column, at: 299), "\(column.header) warmed up")
                try expect(text.contains("\n\(column.header): \(ExportNumber.text(expected))\n"), "tool output lacks \(column.header) in\n\(text)")
            }
            let rich = try ToolDispatcherChecks.expectOK(await ToolDispatcherChecks.call(host, "get_bars", ["symbol": "COINBASE:BTC-USD", "interval": "5m", "limit": 2, "include_indicators": true]), contains: [ChartExport.header])
            try expect(rich.contains("macd_hist"), "bars with indicators carry the new columns")
            let state = try ToolDispatcherChecks.expectOK(await ToolDispatcherChecks.call(host, "get_chart_state"), contains: [])
            let overlays = Indicator.specs.map { "\($0.toolName)=" }
            for name in overlays { try expect(state.contains(name), "chart state lacks \(name)") }
            let first = ChartExport.csv(series, indicators: false).split(separator: "\n").map(String.init)
            try expectEqual(first[0], ChartExport.barHeader)
        },
        Check(name: "Every indicator has a unique tool name, a pane, a colour and exported columns that exist on the series") {
            let specs = Indicator.specs
            try expectEqual(specs.count, Indicator.allCases.count)
            try expectEqual(Set(specs.map(\.toolName)).count, specs.count)
            try expectEqual(specs.map(\.indicator), Indicator.allCases)
            try expectEqual(Indicator.rsi.spec.pane, .rsi)
            try expectEqual(Indicator.macd.spec.pane, .macd)
            try expectEqual(Indicator.bollinger.spec.pane, .price)
            try expectEqual(Indicator.volume.spec.pane, .volume)
            try expect(Indicator.volume.spec.columns.isEmpty, "volume is a raw column, not an indicator column")
            try expect(Indicator.bollinger.spec.columns.count == 3 && Indicator.macd.spec.columns.count == 3, "three columns each")
            try expect(Indicator.macd.spec.accent != nil, "macd signal line has its own colour")
            try expectEqual(Set(IndicatorColumn.allCases), Set(Indicator.columns))
            try expectEqual(Indicator.defaults, [.ema20, .volume])
        },
    ]
}
