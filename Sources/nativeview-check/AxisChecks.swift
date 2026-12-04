import Foundation
import MarketCore

enum AxisChecks {
    static func layout(_ bars: [Bar], _ interval: BarInterval, _ zone: TimeZone, width: Double = 700, range: Range<Int>? = nil) -> TimeAxisLayout {
        TimeAxis.layout(bars: bars, range: range ?? 0..<bars.count, interval: interval, timeZone: zone, width: width)
    }

    static func gapBars(_ layout: TimeAxisLayout) -> Int {
        zip(layout.ticks, layout.ticks.dropFirst()).map { $1.index - $0.index }.min() ?? Int.max
    }

    static let all: [Check] = [
        Check(name: "Price format uses decimals by magnitude with thousands separators") {
            for (value, expected) in [
                (55_000.0, "55,000"), (55_123.4, "55,123"), (1_234.56, "1,234.6"), (346.83, "346.83"), (1.5, "1.50"),
                (0.5231, "0.5231"), (0.05231, "0.05231"), (0.012345, "0.01235"), (0.0000123456, "0.00001235"),
                (-0.5231, "-0.5231"), (-1234.5, "-1,234.5"), (0.0, "0.00"), (1_000_000.0, "1,000,000"),
            ] {
                try expectEqual(PriceFormat.text(value), expected)
            }
            try expectEqual(PriceFormat.text(.nan), "–")
            try expectEqual(PriceFormat.decimals(for: 55_000), 0)
            try expectEqual(PriceFormat.decimals(for: 346.83), 2)
            try expectEqual(PriceFormat.decimals(for: 0.5231), 4)
        },
        Check(name: "Axis across one day change labels the first bar of the new day with the date") {
            let bars = ChartFixtures.bars(from: "2023-11-14T22:00:00Z", count: 48, step: 300)
            let result = layout(bars, .m5, ChartFixtures.utc, width: 600)
            let day = try require(result.ticks.first { $0.emphasis == .boundary }, "a date tick")
            try expectEqual(day.index, 24)
            try expectEqual(day.label, "15 Nov")
            try expectEqual(result.separators, [24])
            for tick in result.ticks where tick.emphasis == .regular {
                try expect(ChartFixtures.isClock(tick.label), "time tick \(tick.label)")
            }
            try expect(zip(result.ticks, result.ticks.dropFirst()).allSatisfy { $0.index < $1.index }, "ticks ascend")
        },
        Check(name: "Axis over three intraday days has one date tick and separator per day change and starts at the left edge") {
            let bars = ChartFixtures.bars(from: "2023-12-01T00:00:00Z", count: 288, step: 900)
            let result = layout(bars, .m15, ChartFixtures.utc, width: 900)
            try expectEqual(result.separators, [96, 192])
            try expectEqual(result.ticks.filter { $0.emphasis == .boundary }.map(\.label), ["2 Dec", "3 Dec"])
            try expectEqual(result.ticks.filter { $0.emphasis == .boundary }.map(\.index), [96, 192])
            let first = try require(result.ticks.first, "first tick")
            try expect(first.index < 12, "a label sits near the left edge, got index \(first.index)")
            let pixelsPerBar = 900 / (288 + TimeAxis.hiddenPadding)
            try expect(Double(gapBars(result)) * pixelsPerBar >= TimeAxis.labelSpacing - 1, "labels never closer than the label spacing")
            try expect(result.ticks.filter { $0.emphasis == .regular }.allSatisfy { ChartFixtures.isClock($0.label) }, "other ticks are times")
        },
        Check(name: "Axis for an equity with overnight gaps shows the date where the new session starts") {
            let first = ChartFixtures.bars(from: "2023-12-04T14:30:00Z", count: 78, step: 300)
            let second = ChartFixtures.bars(from: "2023-12-05T14:30:00Z", count: 78, step: 300)
            let result = layout(first + second, .m5, ChartFixtures.newYork, width: 900)
            try expectEqual(result.separators, [78])
            try expectEqual(result.ticks.first { $0.index == 78 }?.label, "5 Dec")
            try expectEqual(result.ticks.first?.label, "10:00")
            try expect((result.ticks.first?.index ?? 99) < 14, "a label sits near the left edge")
            try expect(result.ticks.filter { $0.emphasis == .regular }.allSatisfy { ChartFixtures.isClock($0.label) }, "time ticks")
        },
        Check(name: "Axis in a non-UTC zone uses local days and local clock times") {
            let bars = ChartFixtures.bars(from: "2023-11-14T17:00:00Z", count: 36, step: 300)
            let result = layout(bars, .m5, ChartFixtures.kolkata, width: 600)
            let day = try require(result.ticks.first { $0.emphasis == .boundary }, "a date tick")
            try expectEqual(day.index, 18)
            try expectEqual(day.label, "15 Nov")
            try expectEqual(ChartClock(timeZone: ChartFixtures.kolkata).full(bars[0].time, interval: .m5), "14 Nov 22:30")
            try expectEqual(ChartClock(timeZone: ChartFixtures.utc).full(bars[0].time, interval: .m5), "14 Nov 17:00")
        },
        Check(name: "Axis on daily bars shows months and the year at a year change") {
            let bars = ChartFixtures.bars(from: "2023-11-01T00:00:00Z", count: 120, step: 86400)
            let result = layout(bars, .d1, ChartFixtures.utc, width: 900)
            try expectEqual(result.separators, [61])
            let year = try require(result.ticks.first { $0.emphasis == .year }, "year tick")
            try expectEqual(year.label, "2024")
            try expectEqual(year.index, 61)
            try expect(result.ticks.contains { $0.label == "Dec" }, "month tick: \(ChartFixtures.labels(result))")
            try expect(result.ticks.contains { $0.label == "Feb" }, "month tick: \(ChartFixtures.labels(result))")
            try expect((result.ticks.first?.index ?? 99) < 12, "left edge labelled")
            let few = layout(Array(bars.prefix(30)), .d1, ChartFixtures.utc, width: 900)
            try expect(few.ticks.contains { $0.label.contains(" ") }, "short daily range uses dates: \(ChartFixtures.labels(few))")
        },
        Check(name: "Axis handles a window in the middle of the loaded bars and a day change at its left edge") {
            let bars = ChartFixtures.bars(from: "2023-11-14T22:00:00Z", count: 96, step: 300)
            let result = layout(bars, .m5, ChartFixtures.utc, width: 500, range: 24..<72)
            try expectEqual(result.ticks.first?.index, 24)
            try expectEqual(result.ticks.first?.label, "15 Nov")
            try expect(!result.separators.contains(24), "no separator on the very left edge")
            try expect(result.ticks.allSatisfy { (24..<72).contains($0.index) }, "ticks inside the window")
            try expectEqual(layout(bars, .m5, ChartFixtures.utc, range: 5..<5).ticks.count, 0)
            try expectEqual(layout(bars, .m5, ChartFixtures.utc, range: 0..<500).ticks.count, 0)
            try expectEqual(layout([], .m5, ChartFixtures.utc).ticks.count, 0)
        },
        Check(name: "Daily bars are dated by their UTC day in every time zone") {
            let bars = ChartFixtures.bars(from: "2023-12-30T00:00:00Z", count: 6, step: 86400)
            let newYork = layout(bars, .d1, ChartFixtures.newYork, width: 400)
            let utc = layout(bars, .d1, ChartFixtures.utc, width: 400)
            try expectEqual(newYork, utc)
            try expectEqual(newYork.ticks.first { $0.emphasis == .year }?.label, "2024")
            try expectEqual(ChartClock.label(bars[0].time, interval: .d1, timeZone: ChartFixtures.newYork), "30 Dec 2023")
            try expectEqual(ChartClock.label(bars[0].time, interval: .h1, timeZone: ChartFixtures.newYork), "29 Dec 19:00")
        },
        Check(name: "Price axis ticks are round values and labels drop decimals the step does not need") {
            let big = PriceScale.ticks(54_380...58_090)
            try expectEqual(big.step, 1_000)
            try expectEqual(big.values.first, 55_000)
            try expectEqual(big.values.last, 58_000)
            try expectEqual(big.values.map { PriceFormat.axisText($0, step: big.step) }.first, "55,000")
            let stock = PriceScale.ticks(344.1...349.7)
            try expectEqual(stock.step, 1)
            try expectEqual(PriceFormat.axisText(346, step: stock.step), "346")
            let fine = PriceScale.ticks(346.1...346.7)
            try expectEqual(fine.step, 0.1)
            try expectEqual(PriceFormat.axisText(346.3, step: fine.step), "346.3")
            let small = PriceScale.ticks(0.5810...0.6260)
            try expectEqual(PriceFormat.axisText(small.values[0], step: small.step), "0.59")
            try expectEqual(PriceFormat.axisText(0.5874, step: 0.005), "0.587")
            try expectEqual(PriceScale.ticks(5...5).values.count, 0)
            try expect(big.values.allSatisfy { $0 >= 54_380 && $0 <= 58_090 }, "ticks stay inside the domain")
        },
        Check(name: "Hover time text matches the axis wording") {
            let clock = ChartClock(timeZone: ChartFixtures.utc)
            let date = ChartFixtures.date("2023-12-03T14:05:00Z")
            try expectEqual(clock.full(date, interval: .m5), "3 Dec 14:05")
            try expectEqual(clock.full(date, interval: .d1), "3 Dec 2023")
            try expectEqual(clock.axisDay(date), "3 Dec")
        },
    ]
}
