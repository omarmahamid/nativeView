import Foundation

public enum PriceFormat {
    public static func decimals(for value: Double) -> Int {
        switch abs(value) {
        case 0: 2
        case 10_000...: 0
        case 1_000...: 1
        case 1...: 2
        case 0.1...: 4
        case 0.01...: 5
        case 0.001...: 6
        default: 8
        }
    }

    public static func text(_ value: Double) -> String {
        text(value, decimals: decimals(for: value))
    }

    public static func text(_ value: Double, decimals digits: Int) -> String {
        guard value.isFinite else { return "–" }
        let raw = String(format: "%.\(digits)f", abs(value))
        let parts = raw.split(separator: ".", maxSplits: 1).map(String.init)
        let whole = grouped(parts[0])
        let body = parts.count == 2 ? whole + "." + parts[1] : whole
        let isZero = !raw.contains { $0 != "0" && $0 != "." }
        return value < 0 && !isZero ? "-" + body : body
    }

    public static func axisText(_ value: Double, step: Double) -> String {
        text(value, decimals: min(decimals(for: value), fractionDigits(step)))
    }

    public static func fractionDigits(_ step: Double) -> Int {
        guard step.isFinite, step > 0 else { return 0 }
        for digits in 0...8 {
            let scaled = step * pow(10, Double(digits))
            if abs(scaled - scaled.rounded()) < 1e-7 * max(1, scaled) { return digits }
        }
        return 8
    }

    private static func grouped(_ digits: String) -> String {
        var result = ""
        for (offset, character) in digits.reversed().enumerated() {
            if offset > 0, offset % 3 == 0 { result.append(",") }
            result.append(character)
        }
        return String(result.reversed())
    }
}
