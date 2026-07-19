import SwiftUI

/// In-app Sync Gateway settings. The URL and username persist to
/// UserDefaults; the password goes to the Keychain (see SyncSettings).
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var settings = SyncSettings.load()
    @State private var validationMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("wss://mac-mini.tailnet.ts.net:4984/docket", text: $settings.url)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif
                    TextField("Username", text: $settings.username)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    SecureField("Password", text: $settings.password)
                } header: {
                    Text("Sync Gateway")
                } footer: {
                    Text("Docket syncs only with Sync Gateway, typically over Tailscale. The password is stored in the Keychain. Leave everything empty to work offline-only.")
                }

                Section {
                    LabeledContent("Status") {
                        SyncStatusIndicator()
                    }
                    if case .error(let message) = model.sync.state {
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(Theme.urgent)
                    }
                    if let validationMessage {
                        Text(validationMessage)
                            .font(.callout)
                            .foregroundStyle(Theme.urgent)
                    }
                    Button("Save & Reconnect") { saveAndReconnect() }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 380)
        #endif
    }

    private func saveAndReconnect() {
        if let problem = settings.validate() {
            validationMessage = problem
            return
        }
        validationMessage = nil
        settings.save()
        Task { await model.reconnectSync() }
    }
}
