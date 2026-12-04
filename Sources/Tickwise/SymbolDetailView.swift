import MarketCore
import SwiftUI

struct ChartKey: Hashable {
    let symbol: Symbol
    let interval: BarInterval
    let credentialRevision: Int
}

struct SymbolDetailView: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol

    var body: some View {
        VStack(spacing: 0) {
            SymbolHeader(symbol: symbol)
            Divider()
            ControlsBar(interval: Binding(get: { model.interval }, set: { model.interval = $0 }))
            ChartArea(symbol: symbol)
        }
        .background(.background)
        .task(id: ChartKey(symbol: symbol, interval: model.interval, credentialRevision: model.credentialRevision)) {
            await model.chart.run(symbol: symbol, interval: model.interval, feed: model.feed(for: symbol.venue), cache: model.cache)
        }
        .navigationTitle(symbol.ticker)
    }
}

struct SymbolHeader: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol

    var body: some View {
        let quote = model.store.quote(for: symbol)
        let price = quote?.price ?? model.chart.series.bars.last?.close
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(symbol.ticker).font(.title2.weight(.bold))
                Text(SymbolCatalog.name(for: symbol) ?? symbol.venue.title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let price {
                Text(Format.price(price)).font(.system(size: 30, weight: .semibold).monospacedDigit())
            }
            if let change = quote?.changeFraction {
                Text(Format.percent(change))
                    .font(.title3.monospacedDigit())
                    .foregroundStyle(Theme.tint(forChange: change))
            }
            StatusBadge(status: model.store.status(for: symbol.venue))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

struct ControlsBar: View {
    @Environment(AppModel.self) private var model
    @Binding var interval: BarInterval

    var body: some View {
        HStack(spacing: 16) {
            Picker("Interval", selection: $interval) {
                ForEach(BarInterval.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 230)
            IndicatorMenu(chart: model.chart)
            Spacer()
            Picker("Style", selection: Binding(get: { model.chart.viewport.style }, set: { model.chart.setStyle($0) })) {
                Text("Candles").tag(ChartStyle.candles)
                Text("Line").tag(ChartStyle.line)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)
            .help("Chart style")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

struct IndicatorMenu: View {
    let chart: ChartModel

    var body: some View {
        Menu {
            Section("Overlays") { items(for: .price) }
            Section("Panes") {
                items(for: .volume)
                items(for: .rsi)
                items(for: .macd)
            }
        } label: {
            Label("Indicators", systemImage: "waveform.path.ecg")
        }
        .menuIndicator(.visible)
        .fixedSize()
        .help("Choose the indicators on the chart")
    }

    private func items(for pane: IndicatorPane) -> some View {
        ForEach(Indicator.allCases.filter { $0.spec.pane == pane }) { indicator in
            Toggle(indicator.spec.title, isOn: Binding(
                get: { chart.viewport.indicators.contains(indicator) },
                set: { _ in chart.toggle(indicator) }
            ))
        }
    }
}

struct ChartArea: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol

    var body: some View {
        let chart = model.chart
        Group {
            if chart.series.bars.isEmpty {
                placeholder(chart.phase)
            } else {
                VStack(spacing: 0) {
                    if chart.phase == .needsCredentials {
                        Label("Add an Alpaca key in Settings to refresh", systemImage: "key").font(.caption).foregroundStyle(.secondary).padding(6)
                    } else if case .failed(let reason) = chart.phase {
                        Label("Showing cached bars. \(reason)", systemImage: "wifi.exclamationmark").font(.caption).foregroundStyle(.secondary).padding(6)
                    }
                    ChartStack(
                        chart: chart,
                        alerts: model.alerts.filter { $0.symbol == symbol },
                        timeZone: .current,
                        interactive: true,
                        onAddAlert: { price in addAlert(price) }
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func addAlert(_ price: Double) {
        let last = model.chart.series.bars.last?.close ?? price
        model.addAlert(symbol: symbol, direction: .automatic(target: price, last: last), price: price)
    }

    @ViewBuilder
    private func placeholder(_ phase: ChartPhase) -> some View {
        switch phase {
        case .loading:
            ProgressView("Loading \(symbol.ticker)").controlSize(.large)
        case .needsCredentials:
            ContentUnavailableView {
                Label("Alpaca key needed", systemImage: "key.fill")
            } description: {
                Text("Add an Alpaca key in Settings to see US equity prices and charts.")
            } actions: {
                SettingsLink { Text("Open Settings") }
            }
        case .failed(let reason):
            ContentUnavailableView("Could not load bars", systemImage: "wifi.exclamationmark", description: Text(reason))
        case .ready:
            ContentUnavailableView("No data", systemImage: "chart.xyaxis.line", description: Text("The venue returned no bars for \(symbol.ticker)."))
        }
    }
}
