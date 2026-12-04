import AppKit
import MarketCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var keyID = ""
    @State private var secret = ""
    @State private var message: String?
    @AppStorage(AgentSettings.commandKey) private var agentCommand = AgentSettings.defaultCommand

    var body: some View {
        Form {
            Section {
                AppearancePicker().pickerStyle(.segmented)
            } footer: {
                Text("System follows your Mac's light or dark setting.")
            }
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
            Section {
                TextField("Command", text: $agentCommand)
                    .font(.body.monospaced())
                HStack {
                    Spacer()
                    Button("Reset") { agentCommand = AgentSettings.defaultCommand }
                        .disabled(agentCommand == AgentSettings.defaultCommand)
                }
                LabeledContent("MCP server") {
                    HStack {
                        Text(McpBinary.path)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .lineLimit(2)
                            .truncationMode(.middle)
                        Button("Copy") { copy(McpBinary.path) }
                    }
                }
                LabeledContent("Terminal Claude Code") {
                    HStack {
                        Text(McpBinary.registrationCommand)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .lineLimit(3)
                            .truncationMode(.middle)
                        Button("Copy") { copy(McpBinary.registrationCommand) }
                    }
                }
            } header: {
                Text("Agent")
            } footer: {
                Text("Run through your login shell when you press Start Claude in the Claude panel. It must speak the Agent Client Protocol over stdio. Takes effect on the next start. The Claude panel gets the tickwise MCP tools automatically. Run the command above once to give terminal Claude Code the same tools, with Tickwise open.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 680)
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

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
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
