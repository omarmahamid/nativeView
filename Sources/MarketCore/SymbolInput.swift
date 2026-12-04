import Foundation

public enum SymbolInput: Equatable, Sendable {
    case empty
    case resolved(Symbol)
    case invalid(String)

    public static func resolve(_ text: String) -> SymbolInput {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        guard let colon = trimmed.firstIndex(of: ":") else { return bare(trimmed) }
        let venueText = String(trimmed[..<colon])
        let ticker = String(trimmed[trimmed.index(after: colon)...])
        guard let venue = Venue(rawValue: venueText.uppercased()) else {
            return .invalid("Unknown venue \(venueText). Use COINBASE or US.")
        }
        return validTicker(ticker).map { .resolved(Symbol(venue: venue, ticker: $0)) } ?? .invalid("Enter a ticker after \(venue.rawValue):.")
    }

    private static func bare(_ text: String) -> SymbolInput {
        guard let ticker = validTicker(text) else { return .invalid("Tickers use letters, digits, dots and dashes.") }
        let venue: Venue = ticker.contains("-") ? .coinbase : .usEquity
        return .resolved(Symbol(venue: venue, ticker: ticker))
    }

    private static func validTicker(_ text: String) -> String? {
        let ticker = text.trimmingCharacters(in: .whitespaces).uppercased()
        let allowed = ticker.allSatisfy { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "-" || $0 == "." }
        return ticker.isEmpty || !allowed ? nil : ticker
    }
}
