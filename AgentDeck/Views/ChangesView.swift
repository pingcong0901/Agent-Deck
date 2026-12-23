import SwiftUI

struct ChangesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let messageID: Message.ID
    let botID: Bot.ID

    @State private var isConfirmingDiscard = false
    @State private var comments: [DiffLine.ID: String] = [:]
    @State private var commenting: DiffLine?
    @State private var commentDraft = ""

    private var changes: ChangeSet? {
        guard case .changes(let changes) = store.messages(for: botID).first(where: { $0.id == messageID })?.content else { return nil }
        return changes
    }

    private var canSendComments: Bool {
        store.bot(botID).map { store.status(of: $0) == .idle } ?? false
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let changes {
                    DiffListView(changes: changes, comments: comments) { line in
                        commentDraft = comments[line.id] ?? ""
                        commenting = line
                    }
                }
            }
            .background(Color.canvas)
            .navigationTitle(changes?.title ?? "")
            .navigationSubtitle("Tap a line to comment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .alert("Comment", isPresented: .init(get: { commenting != nil }, set: { if !$0 { commenting = nil } }), presenting: commenting) { line in
                TextField("What should change?", text: $commentDraft)
                Button("Cancel", role: .cancel) {}
                Button("Save") { save(commentDraft, on: line) }
            }
            .safeAreaInset(edge: .bottom) { actions.readableWidth() }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button(role: .destructive) { isConfirmingDiscard = true } label: {
                Image(systemName: "trash").frame(width: 28, height: 28)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Discard Changes")
            .confirmationDialog("Discard these changes?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) {
                    store.discardChanges(messageID, for: botID)
                    dismiss()
                }
            }

            if comments.isEmpty {
                Button {
                    store.createPullRequest(from: messageID, for: botID)
                    dismiss()
                } label: {
                    Text("Create Pull Request").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .primaryCapsule()
                .accessibilityIdentifier("createPR")
            } else {
                Button(action: sendComments) {
                    Text("Send Comments").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .primaryCapsule()
                .disabled(!canSendComments)
                .accessibilityIdentifier("sendComments")
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private func save(_ text: String, on line: DiffLine) {
        let comment = text.trimmingCharacters(in: .whitespacesAndNewlines)
        comments[line.id] = comment.isEmpty ? nil : comment
    }

    private func sendComments() {
        guard let changes else { return }
        var parts: [String] = []
        for file in changes.files {
            for line in file.lines {
                guard let comment = comments[line.id] else { continue }
                parts.append("\(file.path)\n> \(line.text.trimmingCharacters(in: .whitespaces))\n\(comment)")
            }
        }
        store.send(parts.joined(separator: "\n\n"), to: botID)
        dismiss()
    }
}

/// Every changed file, line by line.
struct DiffListView: View {
    let changes: ChangeSet
    var comments: [DiffLine.ID: String] = [:]
    var onTap: ((DiffLine) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Label(changes.branch, systemImage: "arrow.triangle.branch")
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
            ForEach(changes.files) { file in
                FileDiffView(file: file, comments: comments, onTap: onTap)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FileDiffView: View {
    let file: FileChange
    let comments: [DiffLine.ID: String]
    let onTap: ((DiffLine) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(file.path).font(.subheadline.weight(.semibold)).lineLimit(1).truncationMode(.head)
                Spacer()
                DiffCount(additions: file.additions, deletions: file.deletions).font(.footnote)
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(file.lines) { line in
                        Button { onTap?(line) } label: { row(line) }
                            .buttonStyle(.plain)
                            .allowsHitTesting(onTap != nil)
                    }
                }
                .font(.footnote.monospaced())
                .padding(.vertical, 12)
                .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in max(width, 520) }
            }
            .background(Color.card, in: .rect(cornerRadius: 22))
            .clipShape(.rect(cornerRadius: 22))
            .padding(.horizontal, 16)
            // Code always reads left to right.
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func row(_ line: DiffLine) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(verbatim: line.kind.sign).foregroundStyle(line.kind.color).frame(width: 10)
                Text(verbatim: line.text)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { Rectangle().fill(line.kind.color.opacity(line.kind == .context ? 0 : 0.12)) }
            if let comment = comments[line.id] {
                Label(comment, systemImage: "text.bubble")
                    .font(.footnote)
                    .foregroundStyle(Color.canvas)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.primary, in: .capsule)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
        }
        .contentShape(.rect)
    }
}

private extension DiffLine.Kind {
    var sign: String {
        switch self {
        case .context: " "
        case .added: "+"
        case .removed: "−"
        }
    }

    var color: Color {
        switch self {
        case .context: .secondary
        case .added: .green
        case .removed: .red
        }
    }
}
