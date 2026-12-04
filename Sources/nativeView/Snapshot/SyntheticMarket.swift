import Foundation
import MarketCore

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

enum SyntheticMarket {
    static func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso) ?? Date(timeIntervalSince1970: 0)
    }

    static func times(start: String, count: Int, step: TimeInterval) -> [Date] {
        let origin = date(start)
        return (0..<count).map { origin.addingTimeInterval(Double($0) * step) }
    }

    static func sessionTimes(opens: [String], barsPerSession: Int, step: TimeInterval) -> [Date] {
        opens.flatMap { times(start: $0, count: barsPerSession, step: step) }
    }

    static func weekdayTimes(start: String, count: Int) -> [Date] {
        var result: [Date] = []
        var day = date(start)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        while result.count < count {
            if !calendar.isDateInWeekend(day) { result.append(day) }
            day = day.addingTimeInterval(86400)
        }
        return result
    }

    static func bars(times: [Date], base: Double, volatility: Double, seed: UInt64) -> [Bar] {
        var generator = SeededGenerator(seed: seed)
        var previous = base
        return times.enumerated().map { offset, time in
            let swing = Double.random(in: -1...1, using: &generator)
            let wave = sin(Double(offset) / 23) * 0.35 + sin(Double(offset) / 61) * 0.5
            let close = max(previous * (1 + volatility * (swing + wave)), base * 0.05)
            let reach = Double.random(in: 0.1...1, using: &generator) * volatility * previous
            let tail = Double.random(in: 0.1...1, using: &generator) * volatility * previous
            let activity = Double.random(in: 0.6...1.4, using: &generator)
            defer { previous = close }
            return Bar(
                time: time,
                open: previous,
                high: max(previous, close) + reach,
                low: max(min(previous, close) - tail, base * 0.01),
                close: close,
                volume: 1_000 * activity * (1 + abs(close - previous) / previous * 60)
            )
        }
    }
}
