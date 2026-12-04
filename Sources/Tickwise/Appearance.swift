import AppKit
import MarketCore
import SwiftUI

extension AppearanceMode {
    static var saved: AppearanceMode {
        AppearanceMode(stored: UserDefaults.standard.string(forKey: PreferenceKeys.appearance))
    }

    @MainActor
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

struct AppearancePicker: View {
    @AppStorage(PreferenceKeys.appearance) private var stored = AppearanceMode.system.rawValue

    var body: some View {
        Picker("Appearance", selection: $stored) {
            ForEach(AppearanceMode.allCases) { mode in
                Label(mode.title, systemImage: mode.symbolName).tag(mode.rawValue)
            }
        }
        .onChange(of: stored) { _, value in
            AppearanceMode(stored: value).apply()
        }
    }
}
