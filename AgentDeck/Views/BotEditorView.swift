import SwiftUI

/// Creates a bot, or edits an existing one.
struct BotEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let original: Bot
    @State private var bot: Bot
    @State private var isConfirmingDelete = false
    @State private var isConfirmingDiscard = false
    @State private var isAddingProject = false

    private static let symbols = [
        "command", "hammer", "checkmark.seal", "text.magnifyingglass", "shippingbox", "person.2",
        "paintbrush", "chart.bar", "envelope", "calendar", "globe",
    ]

    init(bot: Bot?) {
        isNew = bot == nil
        let start = bot ?? Bot(name: "", role: "", symbol: "command", cli: .claudeCode, projectID: UUID())
        original = start
        _bot = State(initialValue: start)
    }

    private var project: Project? { store.project(bot.projectID) }
    private var clis: [CLIKind] { store.device(of: bot)?.clis ?? [bot.cli] }

    private var isValid: Bool {
        [bot.name, bot.role].allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty } && project != nil
    }

    private var hasChanges: Bool {
        var comparable = bot
        if isNew {
            // Picked automatically, not typed by the user.
            comparable.projectID = original.projectID
            comparable.cli = original.cli
        }
        return comparable != original
    }

    var body: some View {
        Form {
            Section { symbolPicker }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            identity.listRowBackground(Color.card)
            files.listRowBackground(Color.card)
            work.listRowBackground(Color.card)
            behavior.listRowBackground(Color.card)
            if !isNew { existing.listRowBackground(Color.card) }
        }
        .canvasList()
        .navigationTitle(isNew ? Text("New Bot") : Text("Bot Settings"))
        .focusedPage()
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .cancel) {
                    if hasChanges { isConfirmingDiscard = true } else { cancel() }
                }
                .confirmDiscard(isPresented: $isConfirmingDiscard, discard: cancel)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .confirm) {
                    store.save(bot)
                    if isNew { router.open(bot: bot.id) } else { dismiss() }
                }
                .disabled(!isValid)
                .accessibilityIdentifier("saveBot")
            }
        }
        .onAppear(perform: chooseProject)
        .onChange(of: bot.projectID, matchTool)
        .onChange(of: bot.cli) { bot.model = "" }
        .navigationDestination(isPresented: $isAddingProject) {
            ProjectEditorView(project: nil, onSave: { bot.projectID = $0.id })
        }
    }

    // MARK: Sections

    private var identity: some View {
        Section {
            LabeledField(title: "Name") { TextField(text: $bot.name) { Text(verbatim: "Nova") }.accessibilityIdentifier("botName") }
            LabeledField(title: "What does it do?") {
                TextField("Builds features", text: $bot.role, axis: .vertical).accessibilityIdentifier("botRole")
            }
        }
    }

    private var files: some View {
        Section {
            NavigationLink { BotFilesView(bot: $bot) } label: {
                LabeledContent {
                    Text(bot.files.count + 1, format: .number)
                } label: {
                    Label("Files", systemImage: "doc.text")
                }
            }
            .accessibilityIdentifier("botFiles")
        } footer: {
            Text("AGENT.md, SOUL.md, USER.md and more decide how this bot thinks and works.")
        }
    }

    private var work: some View {
        Section {
            Picker(selection: $bot.projectID) {
                if project == nil { Text("Choose").tag(bot.projectID) }
                ForEach(store.projects) { Text($0.name).tag($0.id) }
            } label: {
                Label("Project", systemImage: "folder")
            }
            Button { isAddingProject = true } label: { Label("New Project", systemImage: "plus") }
            Picker(selection: $bot.cli) {
                ForEach(clis) { Text($0.name).tag($0) }
            } label: {
                Label("Tool", systemImage: "terminal")
            }
            NavigationLink { ModelPicker(cli: bot.cli, model: $bot.model) } label: {
                LabeledContent {
                    if bot.model.isEmpty { Text("Default") } else { Text(verbatim: bot.model) }
                } label: {
                    Label("Model", systemImage: "cpu")
                }
            }
            .accessibilityIdentifier("botModel")
        } footer: {
            Text("The bot works only inside the project folder.")
        }
    }

    private var behavior: some View {
        Section {
            Picker(selection: $bot.approval) {
                ForEach(ApprovalMode.allCases) { Text($0.title).tag($0) }
            } label: {
                Label("Important actions", systemImage: "checkmark.shield")
            }
            NavigationLink { BotToolsView(toolIDs: $bot.toolIDs) } label: {
                LabeledContent {
                    Text(bot.toolIDs.count, format: .number)
                } label: {
                    Label("Connected tools", systemImage: "point.3.connected.trianglepath.dotted")
                }
            }
            Toggle(isOn: $bot.isLead) { Label("Lead the team", systemImage: "crown") }.tint(.green)
        } footer: {
            Text("A lead splits up work and hands it to your other bots.")
        }
    }

    private var existing: some View {
        Section {
            let jobs = store.jobs.filter { $0.botID == bot.id }
            LabeledContent {
                Text(jobs.count { $0.state == .done }, format: .number)
            } label: {
                Label("Tasks done", systemImage: "checkmark.circle")
            }
            Toggle(isOn: $bot.isPaused) { Label("Pause", systemImage: "pause.circle") }.tint(.green)
            Button("Delete Bot", role: .destructive) { isConfirmingDelete = true }
                .tint(.red)
                .confirmationDialog("Delete this bot and its conversations?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Delete Bot", role: .destructive) {
                        router.close()
                        store.deleteBot(bot.id)
                    }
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

    // MARK: Leaving

    private func cancel() {
        if isNew { router.close() } else { dismiss() }
    }

    // MARK: Defaults

    private func chooseProject() {
        guard isNew, project == nil else { return }
        let online = store.projects.first { store.device($0.deviceID)?.isOnline == true }
        if let first = online ?? store.projects.first { bot.projectID = first.id }
    }

    private func matchTool() {
        if !clis.contains(bot.cli), let first = clis.first { bot.cli = first }
    }
}

private struct ModelPicker: View {
    let cli: CLIKind
    @Binding var model: String
    @State private var custom = ""

    var body: some View {
        Form {
            Section {
                Picker("Model", selection: $model) {
                    Text("Default").tag("")
                    ForEach(cli.models, id: \.self) { Text(verbatim: $0).tag($0) }
                    if !model.isEmpty, !cli.models.contains(model) { Text(verbatim: model).tag(model) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("Default uses the model set in \(cli.name).")
            }
            .listRowBackground(Color.card)

            Section {
                TextField("Model name", text: $custom)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(use)
                Button("Use This Model", action: use).disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
            } footer: {
                Text("Type any model name your account can use.")
            }
            .listRowBackground(Color.card)
        }
        .canvasList()
        .navigationTitle("Model")
        .focusedPage()
    }

    private func use() {
        let name = custom.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        model = name
        custom = ""
    }
}

private struct BotToolsView: View {
    @Environment(AppStore.self) private var store
    @Binding var toolIDs: Set<ToolLink.ID>

    var body: some View {
        Form {
            Section {
                ForEach(store.tools) { tool in
                    Toggle(isOn: isOn(tool.id)) { Label(tool.name, systemImage: tool.symbol) }
                        .tint(.green)
                        .disabled(!tool.isConnected)
                }
            } footer: {
                Text("Connect more tools in Connections.")
            }
            .listRowBackground(Color.card)
        }
        .canvasList()
        .navigationTitle("Connected tools")
        .focusedPage()
    }

    private func isOn(_ id: ToolLink.ID) -> Binding<Bool> {
        Binding {
            toolIDs.contains(id)
        } set: { isOn in
            if isOn { toolIDs.insert(id) } else { toolIDs.remove(id) }
        }
    }
}
