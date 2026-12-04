import MarketCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var keyID = ""
    @State private var secret = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                TextField("Key ID", text: $keyID)
                SecureField("Secret", text: $secret)
                HStack {
                    Button("Save to Keychain", action: save)
                        .disabled(keyID.trimmingCharacters(in: .whitespaces).isEmpty || secret.isEmpty)
                    Button("Clear", role: .destructive, action: clear)
                        .disabled(!model.hasCredentials)
                    Spacer()
                    Label(model.hasCredentials ? "Key saved" : "No key", systemImage: model.hasCredentials ? "checkmark.seal.fill" : "key")
                        .foregroundStyle(model.hasCredentials ? Theme.up : .secondary)
                }
                if let message {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Alpaca market data")
            } footer: {
                Text("US equities stream from Alpaca's free IEX feed. The key is stored in the macOS Keychain and never leaves this Mac except to talk to Alpaca.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 280)
    }

    private func save() {
        do {
            try model.saveCredentials(AlpacaCredentials(keyID: keyID.trimmingCharacters(in: .whitespaces), secret: secret))
            keyID = ""
            secret = ""
            message = "Saved. US symbols are reconnecting."
        } catch {
            message = "Could not save: \(error)"
        }
    }

    private func clear() {
        do {
            try model.clearCredentials()
            message = "Key removed."
        } catch {
            message = "Could not clear: \(error)"
        }
    }
}
