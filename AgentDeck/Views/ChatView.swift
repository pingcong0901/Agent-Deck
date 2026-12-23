import PhotosUI
import SwiftUI

struct ChatView: View {
    private enum Sheet: Identifiable {
        case settings, files, history, changes(Message.ID)

        var id: String {
            switch self {
            case .settings: "settings"
            case .files: "files"
            case .history: "history"
            case .changes(let id): id.uuidString
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    let botID: Bot.ID

    @State private var draft = ""
    @State private var attachments: [Attachment] = []
    @State private var sheet: Sheet?

    var body: some View {
        if let bot = store.bot(botID) {
            conversation(bot)
        } else {
            ContentUnavailableView("This bot was deleted", systemImage: "square.stack")
        }
    }

    private func conversation(_ bot: Bot) -> some View {
        let status = store.status(of: bot)

        return transcript(bot)
            .safeAreaInset(edge: .bottom) { bottomBar(bot, status: status).readableWidth() }
            .navigationTitle(bot.name)
            .navigationSubtitle(Text(status.title))
            .navigationBarTitleDisplayMode(.inline)
            // The iPad tab bar sits at the top and has to stay reachable.
            .toolbarVisibility(sizeClass == .compact ? .hidden : .automatic, for: .tabBar)
            .toolbar { menu }
            .sheet(item: $sheet) { content(of: $0, bot: bot) }
            .sensoryFeedback(trigger: status) { (old: BotStatus, new: BotStatus) -> SensoryFeedback? in
                if new == .waiting { return .warning }
                return old == .running && new == .idle ? .success : nil
            }
    }

    private var menu: some View {
        Menu("More", systemImage: "ellipsis") {
            Button("New Conversation", systemImage: "square.and.pencil") { store.startNewConversation(with: botID) }
                .disabled(store.messages(for: botID).isEmpty)
            Button("History", systemImage: "clock.arrow.circlepath") { sheet = .history }
            Divider()
            Button("Files", systemImage: "doc.text") { sheet = .files }
            Button("Bot Settings", systemImage: "slider.horizontal.3") { sheet = .settings }
        }
        .accessibilityIdentifier("botMenu")
    }

    @ViewBuilder
    private func content(of sheet: Sheet, bot: Bot) -> some View {
        switch sheet {
        case .settings: BotEditorView(bot: bot)
        case .files: BotFilesSheet(botID: botID)
        case .history: HistoryView(botID: botID)
        case .changes(let id): ChangesView(messageID: id, botID: botID)
        }
    }

    private func transcript(_ bot: Bot) -> some View {
        let messages: [Message] = store.messages(for: botID)

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(messages) { message in
                    MessageRow(message: message, botID: botID, onReview: { sheet = .changes(message.id) }, onEdit: { draft = $0 })
                }
            }
            .padding(20)
            .readableWidth()
        }
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.top, for: .alignment)
        .scrollDismissesKeyboard(.interactively)
        .animation(.smooth, value: messages)
        .background(Color.canvas)
        .overlay {
            if messages.isEmpty {
                ContentUnavailableView {
                    Label("What should I do first?", systemImage: bot.symbol)
                } description: {
                    Text(bot.role)
                }
            }
        }
    }

    @ViewBuilder
    private func bottomBar(_ bot: Bot, status: BotStatus) -> some View {
        switch status {
        case .paused:
            Button {
                var resumed = bot
                resumed.isPaused = false
                store.save(resumed)
            } label: {
                Text("Resume Bot").fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .primaryCapsule()
            .padding()
        case .offline:
            Label("The device is offline", systemImage: "wifi.slash")
                .font(.subheadline)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .glassEffect(.regular, in: .capsule)
                .padding()
        case .idle, .running, .waiting:
            Composer(draft: $draft, attachments: $attachments, isBusy: status != .idle) {
                store.stop(botID)
            } onSend: { text in
                store.send(text, attachments: attachments, to: botID)
                draft = ""
                attachments = []
            }
        }
    }
}

private struct BotFilesSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let botID: Bot.ID

    var body: some View {
        NavigationStack {
            if let bot = store.bot(botID) {
                BotFilesView(bot: Binding(get: { store.bot(botID) ?? bot }, set: { store.update($0) }))
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
                    }
            }
        }
    }
}

private struct HistoryView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let botID: Bot.ID

    var body: some View {
        let saved = store.history.filter { $0.botID == botID }

        NavigationStack {
            List {
                ForEach(saved) { conversation in
                    Button {
                        store.reopen(conversation)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(conversation.title).font(.body.weight(.medium)).lineLimit(2)
                            Text(conversation.date, format: .dateTime.day().month().hour().minute())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
                    .listSectionSeparator(.hidden, edges: .top)
                }
                .onDelete { offsets in
                    for index in offsets { store.deleteHistory(saved[index]) }
                }
            }
            .listStyle(.plain)
            .background(Color.canvas)
            .overlay {
                if saved.isEmpty {
                    ContentUnavailableView("No earlier conversations", systemImage: "clock.arrow.circlepath")
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The message field. The system keyboard already offers dictation.
private struct Composer: View {
    @Binding var draft: String
    @Binding var attachments: [Attachment]
    let isBusy: Bool
    let onStop: () -> Void
    let onSend: (String) -> Void

    @FocusState private var isFocused: Bool
    @State private var isPickingPhotos = false
    @State private var isPickingFiles = false
    @State private var photos: [PhotosPickerItem] = []

    private var text: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 10) {
            if !attachments.isEmpty { attachmentStrip }
            GlassEffectContainer(spacing: 10) {
                HStack(alignment: .bottom, spacing: 10) {
                    addMenu
                    TextField("Message", text: $draft, axis: .vertical)
                        .focused($isFocused)
                        .lineLimit(1...5)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .frame(minHeight: 46)
                        .contentShape(.rect)
                        .simultaneousGesture(TapGesture().onEnded { isFocused = true })
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 23))
                        .accessibilityIdentifier("messageField")
                    sendButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .photosPicker(isPresented: $isPickingPhotos, selection: $photos, maxSelectionCount: 5, matching: .images)
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            photos = []
            Task { await addPhotos(items) }
        }
        .fileImporter(isPresented: $isPickingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            attachments += ((try? result.get()) ?? []).compactMap(Storage.addFile)
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Photos", systemImage: "photo") { isPickingPhotos = true }
            Button("Files", systemImage: "folder") { isPickingFiles = true }
            Divider()
            Button("Run the tests", systemImage: "testtube.2") { draft = String(localized: "Run the tests") }
            Button("Review the latest changes", systemImage: "checkmark.seal") { draft = String(localized: "Review the latest changes") }
            Button("Summarize today’s work", systemImage: "text.alignleft") { draft = String(localized: "Summarize today’s work") }
        } label: {
            Image(systemName: "plus").font(.body.weight(.medium)).frame(width: 46, height: 46)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel("Add")
    }

    private var attachmentStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(attachments) { attachment in
                    AttachmentChip(attachment: attachment) {
                        attachments.removeAll { $0.id == attachment.id }
                    }
                }
            }
        }
    }

    private var sendButton: some View {
        let isActive = isBusy || !text.isEmpty
        return Button {
            if isBusy { onStop() } else { onSend(text) }
        } label: {
            Image(systemName: isBusy ? "stop.fill" : "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.canvas)
                .frame(width: 46, height: 46)
                .background(Color.primary.opacity(isActive ? 1 : 0.25), in: .circle)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .disabled(!isActive)
        .accessibilityLabel(isBusy ? Text("Stop") : Text("Send"))
        .accessibilityIdentifier(isBusy ? "stop" : "send")
    }

    private func addPhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = Storage.addImage(data) {
                attachments.append(image)
            }
        }
    }
}

struct AttachmentChip: View {
    let attachment: Attachment
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            if attachment.isImage, let image = UIImage(contentsOfFile: Storage.url(of: attachment).path()) {
                Image(uiImage: image).resizable().scaledToFill().frame(width: 32, height: 32).clipShape(.circle)
            } else {
                Image(systemName: attachment.isImage ? "photo" : "doc").frame(width: 32, height: 32)
            }
            Text(verbatim: attachment.name).font(.footnote).lineLimit(1).frame(maxWidth: 140)
            if let onRemove {
                Button("Remove", systemImage: "xmark", action: onRemove)
                    .labelStyle(.iconOnly)
                    .font(.caption2.weight(.bold))
                    .buttonStyle(.plain)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
        .background(Color.card, in: .capsule)
    }
}
