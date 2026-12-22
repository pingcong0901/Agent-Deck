import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @AppStorage("requireFaceID") private var requireFaceID = false

    private var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return locale.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        LabeledContent {
                            HStack(spacing: 6) {
                                Text(language)
                                Image(systemName: "arrow.up.right").font(.footnote)
                            }
                        } label: {
                            Label("Language", systemImage: "globe").foregroundStyle(.primary)
                        }
                    }
                    LabeledContent {
                        Text("Follows system")
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                } footer: {
                    Text("Change the language in the Settings app.")
                }
                .listRowBackground(Color.card)

                Section {
                    Toggle(isOn: .init(get: { requireFaceID }, set: { setRequireFaceID($0) })) {
                        Label("Confirm with Face ID", systemImage: "faceid")
                    }
                    .tint(.green)
                } footer: {
                    Text("Ask for Face ID or your passcode before you allow an action.")
                }
                .listRowBackground(Color.card)

                Section {
                    LabeledContent {
                        Text(version)
                    } label: {
                        Label("Version", systemImage: "info.circle")
                    }
                } footer: {
                    Text("This version shows sample data. Nothing is sent or saved.")
                }
                .listRowBackground(Color.card)
            }
            .canvasList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    /// Turning it on or off both need the owner, so nobody else can switch it off.
    private func setRequireFaceID(_ isOn: Bool) {
        Task {
            if await DeviceOwner.confirm() { requireFaceID = isOn }
        }
    }
}
