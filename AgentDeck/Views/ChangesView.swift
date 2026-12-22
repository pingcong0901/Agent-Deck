import SwiftUI

struct ChangesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let messageID: Message.ID
    let botID: Bot.ID

    @State private var isConfirmingDiscard = false

    private var changes: ChangeSet? {
        guard case .changes(let changes) = store.messages(for: botID).first(where: { $0.id == messageID })?.content else { return nil }
        return changes
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let changes {
                    VStack(alignment: .leading, spacing: 24) {
                        Label(changes.branch, systemImage: "arrow.triangle.branch")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 20)
                        ForEach(changes.files) { FileDiffView(file: $0) }
                    }
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .background(Color.canvas)
            .navigationTitle(changes?.title ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    Button(role: .destructive) { isConfirmingDiscard = true } label: {
                        Image(systemName: "trash").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Discard Changes")
                    .confirmationDialog("Discard these changes?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                        Button("Discard Changes", role: .destructive) { finish(.discarded) }
                    }

                    Button { finish(.accepted) } label: {
                        Text("Create Pull Request").fontWeight(.semibold).frame(maxWidth: .infinity)
                    }
                    .primaryCapsule()
                    .accessibilityIdentifier("createPR")
                }
                .controlSize(.large)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
        }
    }

    private func finish(_ state: ChangeSet.State) {
        store.setChanges(messageID, to: state, for: botID)
        dismiss()
    }
}

private struct FileDiffView: View {
    let file: FileChange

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
                        HStack(spacing: 10) {
                            Text(verbatim: line.kind.sign).foregroundStyle(line.kind.color).frame(width: 10)
                            Text(verbatim: line.text)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background { Rectangle().fill(line.kind.color.opacity(line.kind == .context ? 0 : 0.12)) }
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
