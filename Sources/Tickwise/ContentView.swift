import MarketCore
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationSplitView {
            WatchlistView()
                .navigationSplitViewColumnWidth(min: 230, ideal: 270, max: 360)
        } detail: {
            Group {
                if let symbol = model.selection {
                    SymbolDetailView(symbol: symbol)
                        .id(symbol)
                } else {
                    ContentUnavailableView("No symbol selected", systemImage: "chart.xyaxis.line", description: Text("Pick a symbol from the watchlist or add one."))
                }
            }
            .inspector(isPresented: inspectorPresented) { InspectorContent() }
            .toolbar {
                ToolbarItem {
                    Menu {
                        AppearancePicker().pickerStyle(.inline)
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                    .help("Switch between light and dark")
                }
                ToolbarItem {
                    Button { model.toggleInspector(.alerts) } label: { Label("Alerts", systemImage: model.inspector == .alerts ? "bell.fill" : "bell") }
                        .help("Show or hide price alerts")
                }
                ToolbarItem {
                    Button { model.toggleInspector(.agent) } label: { Label("Claude", systemImage: "sparkles") }
                        .symbolVariant(model.inspector == .agent ? .fill : .none)
                        .help("Show or hide Claude")
                }
            }
        }
        .overlay(alignment: .top) { BannerStack() }
    }

    private var inspectorPresented: Binding<Bool> {
        Binding(
            get: { model.inspector != .none },
            set: { if !$0 { model.inspector = .none } }
        )
    }
}

struct InspectorContent: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.inspector {
        case .agent:
            AgentPanel()
                .inspectorColumnWidth(min: 320, ideal: 420, max: 720)
        case .alerts, .none:
            Group {
                if let symbol = model.selection {
                    AlertsPanel(symbol: symbol)
                } else {
                    Text("Select a symbol to manage its alerts.").foregroundStyle(.secondary).padding()
                }
            }
            .inspectorColumnWidth(min: 260, ideal: 300, max: 380)
        }
    }
}

struct BannerStack: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 8) {
            ForEach(model.banners) { banner in
                HStack(spacing: 10) {
                    Image(systemName: "bell.fill").foregroundStyle(.orange)
                    Text(banner.text).font(.callout.weight(.medium))
                    Button {
                        model.dismissBanner(banner.id)
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.separator))
                .shadow(radius: 6, y: 2)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, 10)
        .animation(.spring(duration: 0.3), value: model.banners)
    }
}
