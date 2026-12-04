import MarketCore
import SwiftUI

struct WatchlistView: View {
    @Environment(AppModel.self) private var model
    @State private var isAdding = false

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            ForEach(Venue.allCases, id: \.self) { venue in
                let symbols = model.watchlist.filter { $0.venue == venue }
                if !symbols.isEmpty {
                    Section {
                        ForEach(symbols) { symbol in
                            WatchlistRow(symbol: symbol)
                                .tag(symbol)
                                .contextMenu {
                                    Button("Remove \(symbol.ticker)", role: .destructive) { model.removeSymbol(symbol) }
                                }
                        }
                    } header: {
                        HStack {
                            Text(venue.title)
                            Spacer()
                            StatusBadge(status: model.store.status(for: venue))
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .onDeleteCommand {
            if let selected = model.selection { model.removeSymbol(selected) }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { isAdding = true } label: { Label("Add Symbol", systemImage: "plus") }
                    .help("Add a symbol")
                Button {
                    if let selected = model.selection { model.removeSymbol(selected) }
                } label: { Label("Remove Symbol", systemImage: "minus") }
                    .help("Remove the selected symbol")
                    .disabled(model.selection == nil)
            }
        }
        .sheet(isPresented: $isAdding) { AddSymbolSheet() }
    }
}

struct WatchlistRow: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol

    var body: some View {
        let quote = model.store.quote(for: symbol)
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(symbol.ticker).font(.body.weight(.semibold))
                if let name = SymbolCatalog.name(for: symbol) {
                    Text(name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            if let quote {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Format.price(quote.price)).font(.body.monospacedDigit())
                    Text(quote.changeFraction.map(Format.percent) ?? "–")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.tint(forChange: quote.changeFraction))
                }
            } else if model.store.status(for: symbol.venue) == .needsCredentials {
                Text("Add key").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("–").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
