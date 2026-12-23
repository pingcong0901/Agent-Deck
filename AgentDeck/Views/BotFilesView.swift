import SwiftUI
import UniformTypeIdentifiers

/// The Markdown files that shape one bot. Pushed inside a navigation stack.
struct BotFilesView: View {
    @Environment(AppStore.self) private var store
    @Binding var bot: Bot

    @State private var isNaming = false
    @State private var isImporting = false
    @State private var newName = ""

    var body: some View {
        @Bindable var store = store

        List {
            Section {
                ForEach($bot.files) { $file in
                    NavigationLink { FileEditorView(file: $file) } label: { FileRow(file: file) }
                        .deleteDisabled(file.isStandard)
                        .accessibilityIdentifier("file-\(file.name)")
                }
                .onDelete { bot.files.remove(atOffsets: $0) }
            } footer: {
                Text("The bot reads these before every task. Write in your own words.")
            }
            .listRowBackground(Color.card)

            Section("Shared with every bot") {
                NavigationLink { FileEditorView(file: $store.userFile) } label: { FileRow(file: store.userFile) }
                    .accessibilityIdentifier("file-USER.md")
            }
            .listRowBackground(Color.card)
        }
        .canvasList()
        .navigationTitle("Files")
        .focusedPage()
        .toolbar {
            Menu("Add File", systemImage: "plus") {
                Button("New File", systemImage: "doc.badge.plus") {
                    newName = ""
                    isNaming = true
                }
                Button("Import from Files", systemImage: "square.and.arrow.down") { isImporting = true }
            }
            .accessibilityIdentifier("addFile")
        }
        .alert("New File", isPresented: $isNaming) {
            TextField(text: $newName) { Text(verbatim: "STYLE.md") }
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Cancel", role: .cancel) {}
            Button("Create") { add(name: newName, text: "") }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .plainText], allowsMultipleSelection: true) { result in
            for url in (try? result.get()) ?? [] { importFile(url) }
        }
        .onDisappear { store.save() }
    }

    /// A file with the same name is replaced, so importing AGENT.md does what you expect.
    private func add(name typed: String, text: String) {
        let name = BotFile.cleanName(typed)
        guard !name.isEmpty else { return }
        if name.uppercased() == BotFile.user.uppercased() {
            if !text.isEmpty { store.userFile.text = text }
        } else if let index = bot.files.firstIndex(where: { $0.name.uppercased() == name.uppercased() }) {
            if !text.isEmpty { bot.files[index].text = text }
        } else {
            bot.files.append(BotFile(name: name, text: text))
        }
    }

    private func importFile(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            store.problem = .file
            return
        }
        add(name: url.lastPathComponent, text: text)
    }
}

private struct FileRow: View {
    let file: BotFile

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: file.name).font(.body.monospaced().weight(.medium))
            Text(BotFile.purpose(of: file.name)).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct FileEditorView: View {
    private enum Mode: Hashable { case edit, preview }

    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Binding var file: BotFile
    /// Typing goes here first. Sending every key through the store lost the last letters.
    @State private var text: String
    @State private var mode = Mode.edit
    @State private var isConfirmingReset = false
    @FocusState private var isFocused: Bool

    private static let personalities: [(LocalizedStringKey, String)] = [
        ("Calm and brief", "personality.brief"),
        ("Warm and encouraging", "personality.warm"),
        ("Strict reviewer", "personality.strict"),
    ]

    init(file: Binding<BotFile>) {
        _file = file
        _text = State(initialValue: file.wrappedValue.text)
    }

    var body: some View {
        Group {
            switch mode {
            case .edit:
                TextEditor(text: $text)
                    .font(.body.monospaced())
                    .focused($isFocused)
                    .scrollDismissesKeyboard(.interactively)
                    // The empty space below the text should start editing too.
                    .simultaneousGesture(TapGesture().onEnded { isFocused = true })
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 16)
                    .readableWidth()
                    .accessibilityIdentifier("fileText")
            case .preview:
                ScrollView {
                    MarkdownText(text).padding(20).readableWidth()
                }
            }
        }
        .background(Color.canvas)
        .safeAreaInset(edge: .top) {
            Picker("View", selection: $mode) {
                Text("Edit").tag(Mode.edit)
                Text("Preview").tag(Mode.preview)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .readableWidth()
        }
        .navigationTitle(Text(verbatim: file.name))
        .navigationSubtitle(Text(BotFile.purpose(of: file.name)))
        .focusedPage()
        .toolbar {
            Menu("More", systemImage: "ellipsis") {
                if file.name == BotFile.soul {
                    Menu("Choose a Personality", systemImage: "theatermasks") {
                        ForEach(Self.personalities, id: \.1) { title, key in
                            Button(title) { text = String(localized: String.LocalizationValue(key)) }
                        }
                    }
                }
                ShareLink(item: text, subject: Text(verbatim: file.name))
                if file.isStandard {
                    Button("Restore Template", systemImage: "arrow.counterclockwise", role: .destructive) { isConfirmingReset = true }
                }
            }
            .accessibilityIdentifier("fileMenu")
        }
        .confirmationDialog("Replace your text with the template?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Restore Template", role: .destructive) { text = BotFile.template(for: file.name) }
        }
        .task(id: text) {
            // Keep the text after a short pause. A new key cancels this and starts over.
            guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
            keep()
        }
        .onChange(of: scenePhase) { if scenePhase != .active { save() } }
        .onDisappear(perform: save)
    }

    private func keep() {
        if file.text != text { file.text = text }
    }

    private func save() {
        keep()
        store.save()
    }
}
