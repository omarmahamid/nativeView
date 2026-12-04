import MarketCore

struct CatalogEntry: Identifiable, Hashable {
    let symbol: Symbol
    let name: String

    var id: String { symbol.id }
}

enum SymbolCatalog {
    static let entries: [CatalogEntry] = [
        entry(.coinbase, "BTC-USD", "Bitcoin"),
        entry(.coinbase, "ETH-USD", "Ethereum"),
        entry(.coinbase, "SOL-USD", "Solana"),
        entry(.coinbase, "XRP-USD", "XRP"),
        entry(.coinbase, "ADA-USD", "Cardano"),
        entry(.coinbase, "DOGE-USD", "Dogecoin"),
        entry(.coinbase, "AVAX-USD", "Avalanche"),
        entry(.coinbase, "LINK-USD", "Chainlink"),
        entry(.coinbase, "LTC-USD", "Litecoin"),
        entry(.coinbase, "DOT-USD", "Polkadot"),
        entry(.usEquity, "AAPL", "Apple"),
        entry(.usEquity, "MSFT", "Microsoft"),
        entry(.usEquity, "NVDA", "NVIDIA"),
        entry(.usEquity, "TSLA", "Tesla"),
        entry(.usEquity, "AMZN", "Amazon"),
        entry(.usEquity, "GOOGL", "Alphabet"),
        entry(.usEquity, "META", "Meta Platforms"),
        entry(.usEquity, "AMD", "Advanced Micro Devices"),
        entry(.usEquity, "SPY", "SPDR S&P 500 ETF"),
        entry(.usEquity, "QQQ", "Invesco QQQ ETF"),
    ]

    static let defaultWatchlist: [Symbol] = ["COINBASE:BTC-USD", "COINBASE:ETH-USD", "COINBASE:SOL-USD", "US:AAPL", "US:TSLA", "US:NVDA"]
        .compactMap { Symbol($0) }

    static func name(for symbol: Symbol) -> String? {
        entries.first { $0.symbol == symbol }?.name
    }

    private static func entry(_ venue: Venue, _ ticker: String, _ name: String) -> CatalogEntry {
        CatalogEntry(symbol: Symbol(venue: venue, ticker: ticker), name: name)
    }
}

extension Venue {
    var title: String {
        switch self {
        case .coinbase: "Crypto · Coinbase"
        case .usEquity: "US Equities · Alpaca IEX"
        }
    }
}
