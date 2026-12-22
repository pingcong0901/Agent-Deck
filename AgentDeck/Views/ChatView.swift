import SwiftUI

struct ChatView: View {
    @Environment(AppStore.self) private var store
    let botID: Bot.ID

    @State private var draft = ""
    @State private var isEditing = false
    @State private var reviewing: Message?
    @FocusState private var isFocused: Bool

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
            .safeAreaInset(edge: .bottom) { composer(bot, status: status) }
            .navigationTitle(bot.name)
            .navigationSubtitle(Text(status.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.hidden, for: .tabBar)
            .toolbar {
                Button("Bot Settings", systemImage: "slider.horizontal.3") { isEditing = true }
                    .accessibilityIdentifier("botSettings")
            }
            .sheet(isPresented: $isEditing) { BotEditorView(bot: bot) }
            .sheet(item: $reviewing) { ChangesView(messageID: $0.id, botID: botID) }
            .sensoryFeedback(trigger: status) { (old: BotStatus, new: BotStatus) -> SensoryFeedback? in
                if new == .waiting { return .warning }
                return old == .running && new == .idle ? .success : nil
            }
    }

    private func transcript(_ bot: Bot) -> some View {
        let messages: [Message] = store.messages(for: botID)

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(messages) { message in
                    MessageRow(message: message, botID: botID) { reviewing = message }
                }
            }
            .padding(20)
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
    private func composer(_ bot: Bot, status: BotStatus) -> some View {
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
            inputBar(isBusy: status != .idle)
        }
    }

    private func inputBar(isBusy: Bool) -> some View {
        GlassEffectContainer(spacing: 10) {
            HStack(alignment: .bottom, spacing: 10) {
                Menu {
                    Button("Run the tests", systemImage: "testtube.2") { draft = String(localized: "Run the tests") }
                    Button("Review the latest changes", systemImage: "checkmark.seal") { draft = String(localized: "Review the latest changes") }
                    Button("Summarize today’s work", systemImage: "text.alignleft") { draft = String(localized: "Summarize today’s work") }
                } label: {
                    Image(systemName: "plus").font(.body.weight(.medium)).frame(width: 46, height: 46)
                }
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Quick actions")

                TextField("Message", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($isFocused)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .frame(minHeight: 46)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 23))
                    .accessibilityIdentifier("messageField")

                sendButton(isBusy: isBusy)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func sendButton(isBusy: Bool) -> some View {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return Button {
            if isBusy {
                store.stop(botID)
            } else {
                store.send(text, to: botID)
                draft = ""
            }
        } label: {
            Image(systemName: isBusy ? "stop.fill" : "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.canvas)
                .frame(width: 46, height: 46)
                .background(Color.primary.opacity(isBusy || !text.isEmpty ? 1 : 0.25), in: .circle)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .disabled(!isBusy && text.isEmpty)
        .accessibilityLabel(isBusy ? Text("Stop") : Text("Send"))
        .accessibilityIdentifier(isBusy ? "stop" : "send")
    }
}
