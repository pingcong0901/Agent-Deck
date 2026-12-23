import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(AppStore.self) private var store
    @AppStorage("requireFaceID") private var requireFaceID = false
    @AppStorage(Notifier.settingKey) private var notifications = false
    @State private var isConfirmingReset = false
    @State private var isShowingNotificationHelp = false

    private var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return locale.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            Form {
                Section {
                    NavigationLink { FileEditorView(file: $store.userFile) } label: {
                        Label("About You", systemImage: "person.text.rectangle")
                    }
                    .accessibilityIdentifier("aboutYou")
                } footer: {
                    Text("Saved as USER.md and shared with every bot.")
                }
                .listRowBackground(Color.card)

                Section {
                    Button(action: openSystemSettings) {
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
                    Toggle(isOn: .init(get: { notifications }, set: { setNotifications($0) })) {
                        Label("Notifications", systemImage: "bell")
                    }
                    .tint(.green)
                }
                .listRowBackground(Color.card)

                Section {
                    LabeledContent {
                        Text(version)
                    } label: {
                        Label("Version", systemImage: "info.circle")
                    }
                    Button("Reset to Sample Data", role: .destructive) { isConfirmingReset = true }
                        .tint(.red)
                        .confirmationDialog("Erase everything and start over?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
                            Button("Erase and Reset", role: .destructive) { store.resetToSampleData() }
                        }
                } footer: {
                    Text("Bots give sample answers in this version. What you write stays on this device.")
                }
                .listRowBackground(Color.card)
            }
            .canvasList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Notifications are off", isPresented: $isShowingNotificationHelp) {
                Button("Open Settings") { openSystemSettings() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow notifications for Agent Deck in the Settings app.")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func setNotifications(_ isOn: Bool) {
        guard isOn else { return notifications = false }
        Task {
            if await Notifier.requestPermission() { notifications = true } else { isShowingNotificationHelp = true }
        }
    }

    /// Turning it on or off both need the owner, so nobody else can switch it off.
    private func setRequireFaceID(_ isOn: Bool) {
        Task {
            if await DeviceOwner.confirm() { requireFaceID = isOn }
        }
    }
}
