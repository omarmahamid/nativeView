import MarketCore
import SwiftUI

struct AddSymbolSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AddSymbolForm(
            catalog: SymbolCatalog.entries,
            isOnWatchlist: { model.watchlist.contains($0) },
            onAdd: { model.addSymbol($0) },
            onDone: { dismiss() }
        )
    }
}

struct AddSymbolForm: View {
    let catalog: [CatalogEntry]
    let isOnWatchlist: (Symbol) -> Bool
    let onAdd: (Symbol) -> Void
    let onDone: () -> Void
    @State var search = ""
    @State var entry = ""
    var offscreen = false

    private var matches: [CatalogEntry] {
        let needle = search.trimmingCharacters(in: .whitespaces).lowercased()
        return catalog.filter {
            needle.isEmpty || $0.symbol.ticker.lowercased().contains(needle) || $0.name.lowercased().contains(needle)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Symbol").font(.title3.weight(.semibold))
            field("Search catalog", text: $search)
            catalogList
            HStack {
                field("Ticker, like AMD or BTC-EUR, or VENUE:TICKER", text: $entry, onSubmit: addEntry)
                Button("Add", action: addEntry)
                    .disabled(resolved == nil)
            }
            resolution
            HStack {
                Spacer()
                Button("Done", action: onDone).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    @ViewBuilder
    private func field(_ prompt: String, text: Binding<String>, onSubmit: @escaping () -> Void = {}) -> some View {
        if offscreen {
            Text(text.wrappedValue.isEmpty ? prompt : text.wrappedValue)
                .foregroundStyle(text.wrappedValue.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
        } else {
            TextField(prompt, text: text)
                .textFieldStyle(.roundedBorder)
                .onSubmit(onSubmit)
        }
    }

    @ViewBuilder
    private var catalogList: some View {
        if offscreen {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(matches.prefix(5)) { catalogRow($0) }
            }
            .frame(maxWidth: .infinity, minHeight: 260, alignment: .topLeading)
        } else {
            List {
                ForEach(Venue.allCases, id: \.self) { venue in
                    let rows = matches.filter { $0.symbol.venue == venue }
                    if !rows.isEmpty {
                        Section(venue.title) {
                            ForEach(rows) { row in
                                catalogRow(row)
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 260)
        }
    }

    private var resolved: Symbol? {
        if case .resolved(let symbol) = SymbolInput.resolve(entry) { symbol } else { nil }
    }

    @ViewBuilder
    private var resolution: some View {
        switch SymbolInput.resolve(entry) {
        case .empty:
            Text("A name with a dash, like BTC-USD, is added to Coinbase. Any other bare ticker is a US equity.")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .resolved(let symbol):
            Label {
                Text(isOnWatchlist(symbol) ? "\(symbol.id) is already on the watchlist. It will be selected." : "Will be added as \(symbol.id), \(symbol.venue.title)")
            } icon: {
                Image(systemName: isOnWatchlist(symbol) ? "checkmark.circle" : "plus.circle.fill")
            }
            .font(.caption)
            .foregroundStyle(isOnWatchlist(symbol) ? Color.secondary : Color.accentColor)
        case .invalid(let reason):
            Text(reason).font(.caption).foregroundStyle(Theme.down)
        }
    }

    private func catalogRow(_ row: CatalogEntry) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(row.symbol.ticker).fontWeight(.medium)
                Text(row.name).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isOnWatchlist(row.symbol) {
                Image(systemName: "checkmark").foregroundStyle(.secondary)
            } else {
                Button("Add") { onAdd(row.symbol) }
            }
        }
    }

    private func addEntry() {
        guard let symbol = resolved else { return }
        onAdd(symbol)
        entry = ""
        onDone()
    }
}
