import MarketCore
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationSplitView {
            WatchlistView()
                .navigationSplitViewColumnWidth(min: 230, ideal: 270, max: 360)
        } detail: {
            if let symbol = model.selection {
                SymbolDetailView(symbol: symbol)
                    .id(symbol)
            } else {
                ContentUnavailableView("No symbol selected", systemImage: "chart.xyaxis.line", description: Text("Pick a symbol from the watchlist or add one."))
            }
        }
        .overlay(alignment: .top) { BannerStack() }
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
