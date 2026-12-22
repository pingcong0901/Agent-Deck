import SwiftUI

/// Creates a bot, or edits an existing one.
struct BotEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    @State private var bot: Bot
    @State private var isConfirmingDelete = false

    private static let symbols = [
        "sparkles", "hammer", "checkmark.seal", "text.magnifyingglass", "shippingbox", "paintbrush",
        "chart.bar", "envelope", "calendar", "globe",
    ]

    init(bot: Bot?) {
        isNew = bot == nil
        _bot = State(initialValue: bot ?? Bot(name: "", role: "", symbol: "sparkles", cli: .claudeCode, deviceID: UUID(), folder: ""))
    }

    private var device: Device? { store.device(bot.deviceID) }

    private var isValid: Bool {
        [bot.name, bot.role, bot.folder].allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty } && device != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    symbolPicker
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    TextField("Name", text: $bot.name).accessibilityIdentifier("botName")
                    TextField("What does it do?", text: $bot.role, axis: .vertical).accessibilityIdentifier("botRole")
                }
                .listRowBackground(Color.card)

                Section {
                    Picker("Device", selection: $bot.deviceID) {
                        if device == nil { Text("Choose").tag(bot.deviceID) }
                        ForEach(store.devices) { Text($0.name).tag($0.id) }
                    }
                    Picker("Tool", selection: $bot.cli) {
                        ForEach(device?.clis ?? [bot.cli]) { Text($0.name).tag($0) }
                    }
                    TextField("Working folder", text: $bot.folder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("botFolder")
                } footer: {
                    Text("The bot works only inside this folder.")
                }
                .listRowBackground(Color.card)

                Section {
                    Picker("Important actions", selection: $bot.approval) {
                        ForEach(ApprovalMode.allCases) { Text($0.title).tag($0) }
                    }
                    if !isNew { Toggle("Pause", isOn: $bot.isPaused).tint(.green) }
                }
                .listRowBackground(Color.card)

                if !isNew {
                    Section {
                        Button("Delete Bot", role: .destructive) { isConfirmingDelete = true }
                            .frame(maxWidth: .infinity)
                            .tint(.red)
                            .confirmationDialog("Delete this bot and its conversation?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                                Button("Delete Bot", role: .destructive) {
                                    store.deleteBot(bot.id)
                                    dismiss()
                                }
                            }
                    }
                    .listRowBackground(Color.card)
                }
            }
            .canvasList()
            .navigationTitle(isNew ? Text("New Bot") : Text("Bot Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        store.save(bot)
                        dismiss()
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("saveBot")
                }
            }
            .onAppear {
                if isNew, device == nil, let first = store.devices.first(where: \.isOnline) ?? store.devices.first {
                    bot.deviceID = first.id
                }
            }
            .onChange(of: bot.deviceID) {
                if let clis = device?.clis, !clis.contains(bot.cli), let first = clis.first { bot.cli = first }
            }
        }
    }

    private var symbolPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Self.symbols, id: \.self) { symbol in
                    let isSelected = symbol == bot.symbol
                    Button { bot.symbol = symbol } label: {
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(isSelected ? Color.canvas : .primary)
                            .frame(width: 52, height: 52)
                            .background(isSelected ? Color.primary : .card, in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
        .accessibilityLabel("Icon")
    }
}
