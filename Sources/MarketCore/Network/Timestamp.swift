import Foundation

enum Timestamp {
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    nonisolated(unsafe) private static let whole: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func parse(_ text: String) -> Date? {
        if let date = fractional.date(from: text) { return date }
        if let date = whole.date(from: text) { return date }
        return truncatingFraction(text).flatMap { fractional.date(from: $0) }
    }

    private static func truncatingFraction(_ text: String) -> String? {
        guard let dot = text.firstIndex(of: "."), let zone = text.lastIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" }), dot < zone else { return nil }
        let digits = text[text.index(after: dot)..<zone]
        guard digits.allSatisfy(\.isNumber) else { return nil }
        return String(text[..<dot]) + "." + String(digits.prefix(3)) + String(text[zone...])
    }
}
