import SwiftUI

/// One-time parent setup: where the Worker is and its password.
/// Everything here is stored in this phone's Keychain only.
struct ParentSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var workerURL = LocalSecrets.get(.workerURL)
    @State private var appToken = LocalSecrets.get(.appToken)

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
            }
            .navigationTitle("Answer server")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        LocalSecrets.set(Self.withScheme(workerURL), for: .workerURL)
                        LocalSecrets.set(appToken, for: .appToken)
                        dismiss()
                    }
                }
            }
        }
    }
}
