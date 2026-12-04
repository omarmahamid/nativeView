import Foundation
import MarketCore

enum IndicatorChecks {
    static let all: [Check] = [
        Check(name: "SMA period 3 over 1...5 is nil,nil,2,3,4") {
            let result = Indicators.sma([1, 2, 3, 4, 5], period: 3)
            try expectEqual(result.count, 5)
            try expect(result[0] == nil && result[1] == nil, "warm-up must be nil")
            try expectClose(result[2], 2)
            try expectClose(result[3], 3)
            try expectClose(result[4], 4)
        },
        Check(name: "SMA with fewer values than period is all nil") {
            try expect(Indicators.sma([1, 2], period: 3).allSatisfy { $0 == nil }, "all nil")
        },
        Check(name: "EMA period 3 seeds with SMA then smooths by 0.5") {
            let result = Indicators.ema([1, 2, 3, 4, 5], period: 3)
            try expect(result[0] == nil && result[1] == nil, "warm-up must be nil")
            try expectClose(result[2], 2)
            try expectClose(result[3], 3)
            try expectClose(result[4], 4)
        },
        Check(name: "RSI Wilder period 3 matches hand-computed 66.6667, 77.7778, 85.1852") {
            let result = Indicators.rsi([10, 11, 12, 11, 12, 13], period: 3)
            try expectEqual(result.count, 6)
            try expect(result[0..<3].allSatisfy { $0 == nil }, "warm-up must be nil")
            try expectClose(result[3], 66.666667, tolerance: 1e-4)
            try expectClose(result[4], 77.777778, tolerance: 1e-4)
            try expectClose(result[5], 85.185185, tolerance: 1e-4)
        },
        Check(name: "RSI of a strictly rising series is 100") {
            let result = Indicators.rsi([1, 2, 3, 4, 5, 6], period: 3)
            try expectClose(result[3], 100)
            try expectClose(result[5], 100)
        },
        Check(name: "RSI with too few values is all nil") {
            try expect(Indicators.rsi([1, 2, 3], period: 14).allSatisfy { $0 == nil }, "all nil")
        },
        Check(name: "VWAP cumulates typical price weighted by volume") {
            let bars = [
                bar(at: 0, high: 12, low: 8, close: 10, volume: 100),
                bar(at: 60, high: 15, low: 9, close: 12, volume: 50),
            ]
            let result = Indicators.vwap(bars, sessionSeconds: nil)
            try expectClose(result[0], 10)
            try expectClose(result[1], (10 * 100 + 12 * 50) / 150)
        },
        Check(name: "VWAP restarts when the session rolls over") {
            let bars = [
                bar(at: 0, high: 12, low: 8, close: 10, volume: 100),
                bar(at: 86400, high: 21, low: 19, close: 20, volume: 10),
            ]
            let result = Indicators.vwap(bars, sessionSeconds: 86400)
            try expectClose(result[0], 10)
            try expectClose(result[1], 20)
        },
        Check(name: "VWAP is nil while cumulative volume is zero") {
            let result = Indicators.vwap([bar(at: 0, high: 2, low: 1, close: 1, volume: 0)], sessionSeconds: nil)
            try expect(result[0] == nil, "nil without volume")
        },
    ]

    static func bar(at seconds: TimeInterval, high: Double, low: Double, close: Double, volume: Double) -> Bar {
        Bar(time: Date(timeIntervalSince1970: seconds), open: close, high: high, low: low, close: close, volume: volume)
    }
}
