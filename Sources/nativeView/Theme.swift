import MarketCore
import SwiftUI

enum Theme {
    static let up = Color(nsColor: .systemGreen)
    static let down = Color(nsColor: .systemRed)
    static let ema20 = Color(nsColor: .systemBlue)
    static let ema50 = Color(nsColor: .systemPurple)
    static let vwap = Color(nsColor: .systemOrange)
    static let rsi = Color(nsColor: .systemIndigo)

    static func tint(forChange change: Double?) -> Color {
        guard let change else { return .secondary }
        if change > 0 { return up }
        if change < 0 { return down }
        return .secondary
    }

    static func tint(for bar: Bar) -> Color {
        bar.close >= bar.open ? up : down
    }
}

enum Format {
    static func price(_ value: Double) -> String {
        let magnitude = abs(value)
        let digits: ClosedRange<Int> = magnitude >= 1000 ? 2...2 : magnitude >= 1 ? 2...4 : 4...6
        return value.formatted(.number.precision(.fractionLength(digits)))
    }

    static func plain(_ value: Double) -> String {
        String(format: abs(value) >= 1 ? "%.2f" : "%.6f", value)
    }

    static func percent(_ fraction: Double) -> String {
        let text = (abs(fraction) * 100).formatted(.number.precision(.fractionLength(2)))
        return (fraction < 0 ? "-" : "+") + text + "%"
    }

    static func volume(_ value: Double) -> String {
        value.formatted(.number.notation(.compactName).precision(.significantDigits(1...4)))
    }

    static func barTime(_ date: Date, interval: BarInterval) -> String {
        switch interval {
        case .d1: date.formatted(.dateTime.year().month(.abbreviated).day())
        default: date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
        }
    }

    static func axisTime(_ date: Date, interval: BarInterval) -> String {
        switch interval {
        case .d1: date.formatted(.dateTime.month(.abbreviated).day())
        case .h1: date.formatted(.dateTime.month(.abbreviated).day().hour())
        default: date.formatted(.dateTime.hour().minute())
        }
    }
}
