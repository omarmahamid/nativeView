import MarketCore
import SwiftUI

struct AddSymbolSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var entry = ""
    @State private var entryError: String?

    private var matches: [CatalogEntry] {
        let needle = search.trimmingCharacters(in: .whitespaces).lowercased()
        return SymbolCatalog.entries.filter {
            needle.isEmpty || $0.symbol.ticker.lowercased().contains(needle) || $0.name.lowercased().contains(needle)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Symbol").font(.title3.weight(.semibold))
            TextField("Search catalog", text: $search)
                .textFieldStyle(.roundedBorder)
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
            HStack {
                TextField("VENUE:TICKER, for example COINBASE:BTC-EUR or US:AMD", text: $entry)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addEntry)
                Button("Add", action: addEntry)
                    .disabled(entry.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let entryError {
                Text(entryError).font(.caption).foregroundStyle(Theme.down)
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    private func catalogRow(_ row: CatalogEntry) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(row.symbol.ticker).fontWeight(.medium)
                Text(row.name).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if model.watchlist.contains(row.symbol) {
                Image(systemName: "checkmark").foregroundStyle(.secondary)
            } else {
                Button("Add") { model.addSymbol(row.symbol) }
            }
        }
    }

    private func addEntry() {
        guard let symbol = Symbol(entry.trimmingCharacters(in: .whitespaces)) else {
            entryError = "Use VENUE:TICKER with venue COINBASE or US."
            return
        }
        model.addSymbol(symbol)
        entry = ""
        entryError = nil
        dismiss()
    }
}
