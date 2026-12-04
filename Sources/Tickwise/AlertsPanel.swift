import MarketCore
import SwiftUI

struct AlertsPanel: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol
    @State private var direction = AlertDirection.above
    @State private var priceText = ""

    private var rules: [AlertRule] {
        model.alerts.filter { $0.symbol == symbol }
    }

    private var parsedPrice: Double? {
        Double(priceText.trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Alerts").font(.headline)
            Text(symbol.id).font(.caption).foregroundStyle(.secondary)
            HStack {
                Picker("Direction", selection: $direction) {
                    ForEach(AlertDirection.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .labelsHidden()
                .frame(width: 90)
                TextField("Price", text: $priceText)
                    .textFieldStyle(.roundedBorder)
                    .monospacedDigit()
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(parsedPrice == nil)
            }
            if rules.isEmpty {
                ContentUnavailableView("No alerts", systemImage: "bell.slash", description: Text("Alerts fire while the app is running."))
            } else {
                List {
                    ForEach(rules) { rule in
                        row(rule)
                    }
                }
                .listStyle(.inset)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .onAppear(perform: prefillPrice)
    }

    private func row(_ rule: AlertRule) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(rule.direction.rawValue.capitalized) \(Format.price(rule.price))")
                    .font(.body.monospacedDigit())
                switch rule.state {
                case .armed:
                    Label("Armed", systemImage: "bell.fill").font(.caption).foregroundStyle(.orange)
                case .fired(let date):
                    Label("Fired \(date.formatted(.dateTime.month(.abbreviated).day().hour().minute()))", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(role: .destructive) { model.removeAlert(rule.id) } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .help("Delete alert")
        }
    }

    private func add() {
        guard let price = parsedPrice, price > 0 else { return }
        model.addAlert(symbol: symbol, direction: direction, price: price)
        priceText = ""
    }

    private func prefillPrice() {
        if priceText.isEmpty, let quote = model.store.quote(for: symbol) {
            priceText = Format.plain(quote.price)
        }
    }
}
