import SwiftUI

/// One-time parent setup: where the Worker is, its password, and (optionally) her name.
/// Everything here is stored in this phone's Keychain only.
struct ParentSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var workerURL = LocalSecrets.get(.workerURL)
    @State private var appToken = LocalSecrets.get(.appToken)
    @State private var childName = LocalSecrets.get(.childName)

    /// Cloudflare shows the address without "https://", so add it when it's missing.
    private static func withScheme(_ address: String) -> String {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.contains("://") ? trimmed : "https://" + trimmed
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://bbbs-worker….workers.dev", text: $workerURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("App password", text: $appToken)
                } header: {
                    Text("Answer server")
                } footer: {
                    Text("The same app password you saved in Cloudflare as APP_TOKEN.")
                }
                Section {
                    TextField("Her name (optional)", text: $childName)
                } footer: {
                    Text("Stays on this phone. It is removed before anything is sent and only added back when the sheep speaks.")
                }
            }
            .navigationTitle("Parent setup")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        LocalSecrets.set(Self.withScheme(workerURL), for: .workerURL)
                        LocalSecrets.set(appToken, for: .appToken)
                        LocalSecrets.set(childName, for: .childName)
                        dismiss()
                    }
                }
            }
        }
    }
}
