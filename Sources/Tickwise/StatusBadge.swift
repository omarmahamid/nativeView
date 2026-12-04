import MarketCore
import SwiftUI

struct StatusBadge: View {
    let status: FeedStatus

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(tint).frame(width: 7, height: 7)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .help(detail)
    }

    private var tint: Color {
        switch status {
        case .idle: .gray
        case .connecting: .orange
        case .live: Theme.up
        case .needsCredentials: .yellow
        case .failed: Theme.down
        }
    }

    private var label: String {
        switch status {
        case .idle: "Idle"
        case .connecting: "Connecting"
        case .live: "Live"
        case .needsCredentials: "Needs key"
        case .failed: "Offline"
        }
    }

    private var detail: String {
        switch status {
        case .needsCredentials: "Add an Alpaca key in Settings"
        case .failed(let reason): reason
        default: label
        }
    }
}
