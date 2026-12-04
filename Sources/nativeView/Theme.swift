import MarketCore
import SwiftUI

enum Theme {
    static let up = Color(nsColor: .systemGreen)
    static let down = Color(nsColor: .systemRed)
    static let alert = Color(nsColor: .systemOrange)
    static let line = Color(nsColor: .systemBlue)
    static let tagFill = Color(nsColor: .labelColor).opacity(0.82)
    static let tagText = Color(nsColor: .windowBackgroundColor)
    static let gridSoft = Color.secondary.opacity(0.25)

    static func color(_ token: IndicatorColor) -> Color {
        switch token {
        case .blue: Color(nsColor: .systemBlue)
        case .purple: Color(nsColor: .systemPurple)
        case .orange: Color(nsColor: .systemOrange)
        case .teal: Color(nsColor: .systemTeal)
        case .indigo: Color(nsColor: .systemIndigo)
        case .gray: Color(nsColor: .secondaryLabelColor)
        }
    }

    static func tint(forChange change: Double?) -> Color {
        guard let change else { return .secondary }
        if change > 0 { return up }
        if change < 0 { return down }
        return .secondary
    }

    static func tint(for bar: Bar) -> Color {
        bar.close >= bar.open ? up : down
    }

    static func tint(up isUp: Bool) -> Color {
        isUp ? up : down
    }
}

enum Format {
    static func price(_ value: Double) -> String {
        PriceFormat.text(value)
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
}
