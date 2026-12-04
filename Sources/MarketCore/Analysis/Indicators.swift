import Foundation

public enum Indicators {
    public static func sma(_ values: [Double], period: Int) -> [Double?] {
        var result = [Double?](repeating: nil, count: values.count)
        guard period > 0, values.count >= period else { return result }
        var window = values[0..<period].reduce(0, +)
        result[period - 1] = window / Double(period)
        for index in period..<values.count {
            window += values[index] - values[index - period]
            result[index] = window / Double(period)
        }
        return result
    }

    public static func ema(_ values: [Double], period: Int) -> [Double?] {
        var result = [Double?](repeating: nil, count: values.count)
        guard period > 0, values.count >= period else { return result }
        let smoothing = 2 / Double(period + 1)
        var current = values[0..<period].reduce(0, +) / Double(period)
        result[period - 1] = current
        for index in period..<values.count {
            current = values[index] * smoothing + current * (1 - smoothing)
            result[index] = current
        }
        return result
    }

    public static func rsi(_ values: [Double], period: Int = 14) -> [Double?] {
        var result = [Double?](repeating: nil, count: values.count)
        guard period > 0, values.count > period else { return result }
        let changes = zip(values.dropFirst(), values).map { $0 - $1 }
        var averageGain = changes[0..<period].map { max($0, 0) }.reduce(0, +) / Double(period)
        var averageLoss = changes[0..<period].map { max(-$0, 0) }.reduce(0, +) / Double(period)
        result[period] = strength(gain: averageGain, loss: averageLoss)
        for index in (period + 1)..<max(values.count, period + 1) {
            let change = changes[index - 1]
            averageGain = (averageGain * Double(period - 1) + max(change, 0)) / Double(period)
            averageLoss = (averageLoss * Double(period - 1) + max(-change, 0)) / Double(period)
            result[index] = strength(gain: averageGain, loss: averageLoss)
        }
        return result
    }

    public static func vwap(_ bars: [Bar], sessionSeconds: TimeInterval?) -> [Double?] {
        var result = [Double?](repeating: nil, count: bars.count)
        var session: Int?
        var priceVolume = 0.0
        var volume = 0.0
        for (index, bar) in bars.enumerated() {
            let bucket = sessionSeconds.map { Int((bar.time.timeIntervalSince1970 / $0).rounded(.down)) }
            if bucket != session {
                session = bucket
                priceVolume = 0
                volume = 0
            }
            priceVolume += (bar.high + bar.low + bar.close) / 3 * bar.volume
            volume += bar.volume
            result[index] = volume > 0 ? priceVolume / volume : nil
        }
        return result
    }

    private static func strength(gain: Double, loss: Double) -> Double {
        if loss == 0 { return gain == 0 ? 50 : 100 }
        return 100 - 100 / (1 + gain / loss)
    }
}
