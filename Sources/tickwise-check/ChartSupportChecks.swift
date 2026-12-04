import Foundation
import MarketCore

enum ChartSupportChecks {
    static let all: [Check] = [
        Check(name: "Bare tickers resolve to a venue and explicit VENUE:TICKER still wins") {
            try expectEqual(SymbolInput.resolve("ANT"), .resolved(Symbol(venue: .usEquity, ticker: "ANT")))
            try expectEqual(SymbolInput.resolve("  brk.b "), .resolved(Symbol(venue: .usEquity, ticker: "BRK.B")))
            try expectEqual(SymbolInput.resolve("BTC-USD"), .resolved(Symbol(venue: .coinbase, ticker: "BTC-USD")))
            try expectEqual(SymbolInput.resolve("eth-eur"), .resolved(Symbol(venue: .coinbase, ticker: "ETH-EUR")))
            try expectEqual(SymbolInput.resolve("coinbase:sol-usd"), .resolved(Symbol(venue: .coinbase, ticker: "SOL-USD")))
            try expectEqual(SymbolInput.resolve("US:AMD"), .resolved(Symbol(venue: .usEquity, ticker: "AMD")))
            try expectEqual(SymbolInput.resolve("US:BTC-USD"), .resolved(Symbol(venue: .usEquity, ticker: "BTC-USD")))
        },
        Check(name: "Symbol input reports empty and invalid entries") {
            try expectEqual(SymbolInput.resolve("   "), .empty)
            for text in ["NOPE:X", "US:", "COINBASE:", "A B", "AA$", "US:A B"] {
                guard case .invalid(let reason) = SymbolInput.resolve(text) else { throw CheckFailure(description: "\(text) should be invalid") }
                try expect(!reason.isEmpty, "reason for \(text)")
            }
        },
        Check(name: "Decimation groups cover the window exactly and cap the mark count") {
            let wide = Decimation.groups(window: 0..<2000)
            try expect(wide.count <= Decimation.maxMarks, "got \(wide.count)")
            try expectEqual(wide.first?.range.lowerBound, 0)
            try expectEqual(wide.last?.range.upperBound, 2000)
            try expect(zip(wide, wide.dropFirst()).allSatisfy { $0.range.upperBound == $1.range.lowerBound }, "contiguous")
            let narrow = Decimation.groups(window: 100..<220)
            try expectEqual(narrow.count, 120)
            try expect(narrow.allSatisfy { $0.range.count == 1 }, "one bar per mark when it fits")
            try expectEqual(narrow[0].x, 100)
            try expectEqual(Decimation.groups(window: 5..<5).count, 0)
        },
        Check(name: "A bar group aggregates open, close, extremes and average volume") {
            let bars = [
                Bar(time: StateChecks.origin, open: 10, high: 12, low: 9, close: 11, volume: 4),
                Bar(time: StateChecks.origin.addingTimeInterval(60), open: 11, high: 15, low: 10, close: 14, volume: 8),
                Bar(time: StateChecks.origin.addingTimeInterval(120), open: 14, high: 14, low: 8, close: 9, volume: 6),
            ]
            let group = BarGroup(range: 0..<3)
            try expectEqual(group.aggregate(bars), Bar(time: StateChecks.origin, open: 10, high: 15, low: 8, close: 9, volume: 6))
            try expectEqual(group.x, 1)
            try expectEqual(group.width, 3)
        },
        Check(name: "Price scale pads the visible range, includes enabled overlays and finds the extremes") {
            let bars = ChartFixtures.bars(from: "2023-11-14T00:00:00Z", count: 60, step: 300)
            let series = ChartSeries(bars: bars, interval: .m5)
            let window = 30..<60
            let plain = PriceScale.domain(series: series, window: window, style: .candles, indicators: [])
            let slice = bars[window]
            let low = try require(slice.map(\.low).min(), "low")
            let high = try require(slice.map(\.high).max(), "high")
            try expectClose(plain.lowerBound, low - (high - low) * 0.06)
            try expectClose(plain.upperBound, high + (high - low) * 0.06)
            let extremes = try require(PriceScale.extremes(series: series, window: window, style: .candles), "extremes")
            try expectEqual(extremes.highPrice, high)
            try expectEqual(extremes.lowPrice, low)
            try expectEqual(bars[extremes.highIndex].high, high)
            try expect(window.contains(extremes.highIndex) && window.contains(extremes.lowIndex), "markers inside the window")
            let line = try require(PriceScale.extremes(series: series, window: window, style: .line), "line extremes")
            try expectEqual(line.highPrice, slice.map(\.close).max() ?? 0)
            let bands = PriceScale.domain(series: series, window: window, style: .candles, indicators: [.bollinger])
            try expect(bands.upperBound >= plain.upperBound && bands.lowerBound <= plain.lowerBound, "bands widen or keep the scale")
            let volumeOnly = PriceScale.domain(series: series, window: window, style: .candles, indicators: [.volume, .rsi])
            try expectEqual(volumeOnly, plain)
            try expect(PriceScale.extremes(series: series, window: 50..<80, style: .candles) == nil, "window outside the bars")
        },
        Check(name: "Plot mapping converts between bar index, price and pixels both ways") {
            let mapping = PlotMapping(xDomain: 99.2...222.5, yDomain: 90...110, width: 1233, height: 400)
            try expectClose(mapping.x(of: 99.2), 0)
            try expectClose(mapping.x(of: 222.5), 1233)
            try expectClose(mapping.index(atX: mapping.x(of: 150)), 150)
            try expectClose(mapping.y(of: 110), 0)
            try expectClose(mapping.y(of: 90), 400)
            try expectClose(mapping.price(atY: mapping.y(of: 101.25)), 101.25)
            try expectClose(mapping.price(atFraction: 0.25), 105)
            try expectClose(mapping.pixelsPerBar, 10)
        },
        Check(name: "Legend shows each enabled price overlay with formatted values at the chosen bar") {
            let bars = ChartFixtures.bars(from: "2023-11-14T00:00:00Z", count: 80, step: 300)
            let series = ChartSeries(bars: bars, interval: .m5)
            let entries = IndicatorLegend.entries(series: series, indicators: [.ema20, .bollinger, .rsi, .volume], pane: .price, at: 70)
            try expectEqual(entries.map(\.indicator), [.ema20, .bollinger])
            try expectEqual(entries[0].values, [PriceFormat.text(try require(series.ema20[70], "ema"))])
            try expectEqual(entries[1].values.count, 3)
            try expect(entries[1].text.hasPrefix("Bollinger 20, 2  "), entries[1].text)
            let warming = IndicatorLegend.entry(.ema20, series, 3)
            try expectEqual(warming.values, ["–"])
            let rsi = IndicatorLegend.entry(.rsi, series, 70)
            try expectEqual(rsi.values, [String(format: "%.1f", try require(series.rsi[70], "rsi"))])
            try expectEqual(IndicatorLegend.entries(series: series, indicators: [.macd], pane: .macd, at: 70).first?.values.count, 3)
            try expectEqual(IndicatorLegend.entry(.ema20, series, 500).values, ["–"])
        },
        Check(name: "Bar change is measured against the previous close and the open for the first bar") {
            let bars = [
                StateChecks.bar(0, open: 100, close: 110),
                StateChecks.bar(60, open: 111, close: 99),
                StateChecks.bar(120, open: 98, close: 99),
            ]
            try expectClose(BarChange.fraction(bars, at: 0), 0.1)
            try expectClose(BarChange.fraction(bars, at: 1), (99.0 - 110.0) / 110.0)
            try expectClose(BarChange.fraction(bars, at: 2), 0)
            try expect(BarChange.fraction(bars, at: 9) == nil, "out of range")
            try expect(BarChange.isUp(bars, at: 0) && !BarChange.isUp(bars, at: 1) && BarChange.isUp(bars, at: 2), "up/down against previous close")
        },
    ]
}
