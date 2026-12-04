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
    @State private var interval = BarInterval.m5
    @State private var visibleCount = 120
    @State private var showsAlerts = false

    var body: some View {
        VStack(spacing: 0) {
            SymbolHeader(symbol: symbol)
            Divider()
            ControlsBar(interval: $interval, visibleCount: $visibleCount)
            ChartArea(symbol: symbol, interval: interval, visibleCount: visibleCount)
        }
        .background(.background)
        .task(id: ChartKey(symbol: symbol, interval: interval, credentialRevision: model.credentialRevision)) {
            await model.chart.run(symbol: symbol, interval: interval, feed: model.feed(for: symbol.venue), cache: model.cache)
        }
        .inspector(isPresented: $showsAlerts) {
            AlertsPanel(symbol: symbol)
                .inspectorColumnWidth(min: 260, ideal: 300, max: 380)
        }
        .toolbar {
            ToolbarItem {
                Button { showsAlerts.toggle() } label: { Label("Alerts", systemImage: showsAlerts ? "bell.fill" : "bell") }
                    .help("Show or hide price alerts")
            }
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
    @Binding var visibleCount: Int

    var body: some View {
        HStack(spacing: 16) {
            Picker("Interval", selection: $interval) {
                ForEach(BarInterval.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 230)
            HStack(spacing: 6) {
                ForEach(ChartIndicator.allCases) { indicator in
                    Toggle(indicator.rawValue, isOn: Binding(
                        get: { model.chart.enabled.contains(indicator) },
                        set: { _ in model.chart.toggle(indicator) }
                    ))
                    .toggleStyle(.button)
                    .controlSize(.small)
                }
            }
            Spacer()
            Picker("Bars", selection: $visibleCount) {
                Text("60").tag(60)
                Text("120").tag(120)
                Text("250").tag(250)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)
            .help("Visible bars")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

struct ChartArea: View {
    @Environment(AppModel.self) private var model
    let symbol: Symbol
    let interval: BarInterval
    let visibleCount: Int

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
                    ChartStack(series: chart.series, interval: chart.interval, enabled: chart.enabled, visibleCount: visibleCount)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
