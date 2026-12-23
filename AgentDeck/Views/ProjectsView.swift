import SwiftUI
import WebKit

struct ProjectsView: View {
    @Environment(AppStore.self) private var store
    @State private var isAdding = false

    var body: some View {
        NavigationStack {
            List(store.projects) { project in
                NavigationLink(value: ProjectRoute.project(project.id)) { ProjectRow(project: project) }
                    .listSectionSeparator(.hidden, edges: .top)
                    .accessibilityIdentifier("project-\(project.name)")
            }
            .listStyle(.plain)
            .overlay {
                if store.projects.isEmpty {
                    ContentUnavailableView {
                        Label("No projects yet", systemImage: "folder")
                    } description: {
                        Text("A project is a folder on one of your devices.")
                    } actions: {
                        Button("New Project") { isAdding = true }.primaryCapsule()
                    }
                }
            }
            .background(Color.canvas)
            .navigationTitle("Projects")
            .projectDestinations()
            .toolbar {
                Button("New Project", systemImage: "plus") { isAdding = true }
                    .accessibilityIdentifier("newProject")
            }
            .sheet(isPresented: $isAdding) { ProjectEditorView(project: nil) }
        }
    }
}

enum ProjectRoute: Hashable {
    case project(Project.ID)
    case node(Project.ID, [String])
    case preview(Project.ID)
    case pullRequest(PullRequest.ID)
}

extension View {
    func projectDestinations() -> some View {
        navigationDestination(for: ProjectRoute.self) { route in
            switch route {
            case .project(let id): ProjectDetailView(projectID: id)
            case .node(let id, let path): FileNodeView(projectID: id, path: path)
            case .preview(let id): PreviewView(projectID: id)
            case .pullRequest(let id): PullRequestView(id: id)
            }
        }
    }
}

struct ProjectRow: View {
    @Environment(AppStore.self) private var store
    let project: Project

    var body: some View {
        HStack(spacing: 14) {
            BotAvatar(symbol: "folder")
            VStack(alignment: .leading, spacing: 4) {
                Text(project.name).font(.headline)
                Text(verbatim: project.repository.isEmpty ? project.folder : project.repository)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let device = store.device(project.deviceID) {
                    Label(device.name, systemImage: device.symbol).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("No device").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

private struct ProjectDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let projectID: Project.ID
    @State private var isEditing = false

    var body: some View {
        if let project = store.project(projectID) {
            list(project)
        }
    }

    private func list(_ project: Project) -> some View {
        let bots = store.bots(in: projectID)
        let pullRequests = store.pullRequests.filter { $0.projectID == projectID }

        return List {
            Section {
                if !project.previewHTML.isEmpty {
                    NavigationLink(value: ProjectRoute.preview(projectID)) { Label("Preview", systemImage: "play.rectangle") }
                        .accessibilityIdentifier("openPreview")
                }
                LabeledContent {
                    Text(verbatim: project.folder)
                } label: {
                    Label("Folder", systemImage: "folder")
                }
                if !project.repository.isEmpty {
                    LabeledContent {
                        Text(verbatim: project.branch)
                    } label: {
                        Label("Branch", systemImage: "arrow.triangle.branch")
                    }
                }
            }
            .listRowBackground(Color.card)

            if !bots.isEmpty {
                Section("Bots") {
                    ForEach(bots) { bot in
                        Button { router.open(bot: bot.id) } label: { BotRow(bot: bot) }
                    }
                }
                .listRowBackground(Color.card)
            }

            if !pullRequests.isEmpty {
                Section("Pull Requests") {
                    ForEach(pullRequests) { request in
                        NavigationLink(value: ProjectRoute.pullRequest(request.id)) { PullRequestRow(request: request) }
                            .accessibilityIdentifier("pr-\(request.number)")
                    }
                }
                .listRowBackground(Color.card)
            }

            Section("Files") {
                if project.files.isEmpty {
                    Text("Files appear when the device is connected.").foregroundStyle(.secondary)
                }
                FileNodeRows(projectID: projectID, nodes: project.files, path: [])
            }
            .listRowBackground(Color.card)
        }
        .canvasList()
        .navigationTitle(project.name)
        .toolbar {
            Button("Edit Project", systemImage: "slider.horizontal.3") { isEditing = true }
        }
        .sheet(isPresented: $isEditing) {
            ProjectEditorView(project: project, onDelete: { dismiss() })
        }
    }
}

private struct FileNodeRows: View {
    let projectID: Project.ID
    let nodes: [FileNode]
    let path: [String]

    var body: some View {
        ForEach(nodes) { node in
            NavigationLink(value: ProjectRoute.node(projectID, path + [node.name])) {
                Label { Text(verbatim: node.name) } icon: {
                    Image(systemName: node.children == nil ? "doc.text" : "folder")
                }
            }
            .accessibilityIdentifier("node-\(node.name)")
        }
    }
}

/// A folder's contents, or one file with line numbers.
private struct FileNodeView: View {
    @Environment(AppStore.self) private var store
    let projectID: Project.ID
    let path: [String]
    @State private var question: FileQuestion?

    var body: some View {
        let node = store.project(projectID)?.node(at: path)

        Group {
            if let children = node?.children {
                List { FileNodeRows(projectID: projectID, nodes: children, path: path).listRowBackground(Color.card) }
                    .canvasList()
            } else {
                source(node?.text ?? "")
            }
        }
        .navigationTitle(Text(verbatim: path.last ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $question) { AskAboutFileView(projectID: projectID, question: $0) }
    }

    private func source(_ text: String) -> some View {
        let lines = text.trimmingCharacters(in: .newlines).components(separatedBy: "\n")

        return ScrollView {
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                        Button { question = FileQuestion(path: path.joined(separator: "/"), line: index + 1) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                Text(verbatim: "\(index + 1)").foregroundStyle(.tertiary).frame(minWidth: 26, alignment: .trailing)
                                Text(verbatim: line.isEmpty ? " " : line)
                            }
                            .padding(.vertical, 3)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.footnote.monospaced())
                .padding(16)
            }
        }
        .background(Color.canvas)
        .navigationSubtitle("Tap a line to ask a bot")
        .toolbar {
            Button("Ask a Bot", systemImage: "text.bubble") {
                question = FileQuestion(path: path.joined(separator: "/"), line: nil)
            }
            .accessibilityIdentifier("askAboutFile")
        }
    }
}

private struct FileQuestion: Identifiable {
    let path: String
    let line: Int?

    var place: String { line.map { "\(path):\($0)" } ?? path }
    var id: String { place }
}

private struct AskAboutFileView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let projectID: Project.ID
    let question: FileQuestion
    @State private var text = ""
    @State private var botID: Bot.ID?

    private var ready: [Bot] { store.bots(in: projectID).filter { store.status(of: $0) == .idle } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if ready.isEmpty {
                        Text("Every bot in this project is busy.").foregroundStyle(.secondary)
                    } else {
                        Picker("Bot", selection: $botID) {
                            ForEach(ready) { Text($0.name).tag(Optional($0.id)) }
                        }
                    }
                    TextField("What should change?", text: $text, axis: .vertical).lineLimit(3...8)
                } header: {
                    Text(verbatim: question.place).textCase(nil)
                }
                .listRowBackground(Color.card)
            }
            .canvasList()
            .navigationTitle("Ask a Bot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", systemImage: "arrow.up", role: .confirm, action: send)
                        .disabled(botID == nil || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { botID = ready.first?.id }
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        guard let botID else { return }
        store.send("\(question.place)\n\(text)", to: botID)
        dismiss()
        router.open(bot: botID)
    }
}

private struct PreviewView: View {
    @Environment(AppStore.self) private var store
    let projectID: Project.ID
    @State private var page = WebPage()

    var body: some View {
        WebView(page)
            .navigationTitle("Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Reload", systemImage: "arrow.clockwise", action: load) }
            .onAppear(perform: load)
    }

    private func load() {
        guard let html = store.project(projectID)?.previewHTML else { return }
        page.load(html: html, baseURL: URL(string: "about:blank")!)
    }
}

private struct PullRequestRow: View {
    let request: PullRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(request.changes.title).font(.body.weight(.medium))
            HStack(spacing: 8) {
                Text(verbatim: "#\(request.number)")
                Text(request.state.title)
                DiffCount(additions: request.changes.additions, deletions: request.changes.deletions)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct PullRequestView: View {
    @Environment(AppStore.self) private var store
    let id: PullRequest.ID
    @State private var isConfirmingMerge = false

    var body: some View {
        if let request = store.pullRequests.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(request.changes.title).font(.title2.bold())
                    HStack(spacing: 10) {
                        Text(request.state.title)
                        if let name = store.bot(request.botID)?.name { Text(name) }
                        Text(request.date, format: .relative(presentation: .named))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                DiffListView(changes: request.changes)
            }
            .background(Color.canvas)
            .navigationTitle(Text(verbatim: "#\(request.number)"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if request.state == .open { actions(request).readableWidth() }
            }
        }
    }

    private func actions(_ request: PullRequest) -> some View {
        HStack(spacing: 10) {
            Button { store.setPullRequest(id, to: .closed) } label: {
                Text("Close").frame(maxWidth: .infinity)
            }
            .secondaryCapsule()
            Button { isConfirmingMerge = true } label: {
                Text("Merge").fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .primaryCapsule()
            .accessibilityIdentifier("merge")
            .confirmationDialog("Merge into the main branch?", isPresented: $isConfirmingMerge, titleVisibility: .visible) {
                Button("Merge") { store.setPullRequest(id, to: .merged) }
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

struct ProjectEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let onSave: (Project) -> Void
    private let onDelete: () -> Void
    @State private var project: Project
    @State private var isConfirmingDelete = false

    init(project: Project?, onDelete: @escaping () -> Void = {}, onSave: @escaping (Project) -> Void = { _ in }) {
        isNew = project == nil
        self.onSave = onSave
        self.onDelete = onDelete
        _project = State(initialValue: project ?? Project(name: "", deviceID: UUID(), folder: ""))
    }

    private var isValid: Bool {
        [project.name, project.folder].allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty } && store.device(project.deviceID) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $project.name).accessibilityIdentifier("projectName")
                    Picker("Device", selection: $project.deviceID) {
                        if store.device(project.deviceID) == nil { Text("Choose").tag(project.deviceID) }
                        ForEach(store.devices) { Text($0.name).tag($0.id) }
                    }
                    plainField("Working folder", text: $project.folder).accessibilityIdentifier("projectFolder")
                } footer: {
                    Text("For example ~/Projects/my-app")
                }
                .listRowBackground(Color.card)

                Section {
                    plainField("owner/name", text: $project.repository)
                    if !project.repository.isEmpty { plainField("Branch", text: $project.branch) }
                } header: {
                    Text("GitHub repository (optional)")
                }
                .listRowBackground(Color.card)

                if !isNew { deleteSection.listRowBackground(Color.card) }
            }
            .canvasList()
            .navigationTitle(isNew ? Text("New Project") : Text("Edit Project"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        store.save(project)
                        onSave(project)
                        dismiss()
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("saveProject")
                }
            }
            .onAppear {
                if isNew, store.device(project.deviceID) == nil, let first = store.devices.first(where: \.isOnline) ?? store.devices.first {
                    project.deviceID = first.id
                }
            }
        }
    }

    private var deleteSection: some View {
        let isUsed = !store.bots(in: project.id).isEmpty

        return Section {
            Button("Delete Project", role: .destructive) { isConfirmingDelete = true }
                .tint(.red)
                .disabled(isUsed)
                .confirmationDialog("Remove this project from Agent Deck?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Delete Project", role: .destructive) {
                        store.deleteProject(project.id)
                        dismiss()
                        onDelete()
                    }
                }
        } footer: {
            if isUsed { Text("Move or delete its bots first.") } else { Text("Files on your device are not deleted.") }
        }
    }

    private func plainField(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        TextField(title, text: text).textInputAutocapitalization(.never).autocorrectionDisabled()
    }
}
