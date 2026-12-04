import Foundation

public struct BollingerBands: Sendable, Equatable {
    public let upper: [Double?]
    public let middle: [Double?]
    public let lower: [Double?]
}

public struct MACDSeries: Sendable, Equatable {
    public let line: [Double?]
    public let signal: [Double?]
    public let histogram: [Double?]
}

extension Indicators {
    public static func bollinger(_ values: [Double], period: Int = 20, deviations: Double = 2) -> BollingerBands {
        let middle = sma(values, period: period)
        var upper = [Double?](repeating: nil, count: values.count)
        var lower = upper
        for index in values.indices {
            guard let mean = middle[index] else { continue }
            let window = values[(index - period + 1)...index]
            let variance = window.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(period)
            let spread = deviations * variance.squareRoot()
            upper[index] = mean + spread
            lower[index] = mean - spread
        }
        return BollingerBands(upper: upper, middle: middle, lower: lower)
    }

    public static func macd(_ values: [Double], fast: Int = 12, slow: Int = 26, signal: Int = 9) -> MACDSeries {
        let empty = [Double?](repeating: nil, count: values.count)
        guard fast > 0, slow > fast, signal > 0 else { return MACDSeries(line: empty, signal: empty, histogram: empty) }
        let fastLine = ema(values, period: fast)
        let slowLine = ema(values, period: slow)
        let line: [Double?] = zip(fastLine, slowLine).map { pair in
            guard let fast = pair.0, let slow = pair.1 else { return nil }
            return fast - slow
        }
        guard let start = line.firstIndex(where: { $0 != nil }) else { return MACDSeries(line: line, signal: empty, histogram: empty) }
        let tail = line[start...].compactMap { $0 }
        var signalLine = empty
        for (offset, value) in ema(tail, period: signal).enumerated() {
            signalLine[start + offset] = value
        }
        let histogram: [Double?] = zip(line, signalLine).map { pair in
            guard let line = pair.0, let signal = pair.1 else { return nil }
            return line - signal
        }
        return MACDSeries(line: line, signal: signalLine, histogram: histogram)
    }
}
