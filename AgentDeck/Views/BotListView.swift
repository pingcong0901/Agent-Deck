import SwiftUI

struct BotListView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var isAdding = false
    @State private var isShowingSettings = false

    var body: some View {
        @Bindable var router = router

        // One column on iPhone, list and conversation side by side on iPad.
        NavigationSplitView(preferredCompactColumn: $router.column) {
            List(store.bots) { bot in
                let isSelected = sizeClass == .regular && router.botID == bot.id
                Button { router.open(bot: bot.id) } label: {
                    BotRow(bot: bot).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                    .listRowBackground(isSelected ? Color.card : Color.clear)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .listRowInsets(.init(top: 14, leading: 20, bottom: 14, trailing: 20))
                    .listSectionSeparator(.hidden, edges: .top)
                    .accessibilityIdentifier("bot-\(bot.name)")
            }
            .listStyle(.plain)
            .overlay { if store.bots.isEmpty { emptyState } }
            .background(Color.canvas)
            .navigationTitle("Bots")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "person") { isShowingSettings = true }
                        .accessibilityIdentifier("settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New Bot", systemImage: "plus") { isAdding = true }
                        .accessibilityIdentifier("newBot")
                }
            }
        } detail: {
            NavigationStack {
                if let id = router.botID {
                    ChatView(botID: id).id(id)
                } else {
                    ContentUnavailableView("Choose a bot", systemImage: "square.stack")
                }
            }
        }
        .sheet(isPresented: $isAdding) { BotEditorView(bot: nil) }
        .sheet(isPresented: $isShowingSettings) { SettingsView() }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No bots yet", systemImage: "square.stack")
        } description: {
            Text("Create a bot and give it something to do.")
        } actions: {
            Button("New Bot") { isAdding = true }.primaryCapsule()
        }
    }
}

struct BotRow: View {
    @Environment(AppStore.self) private var store
    let bot: Bot

    var body: some View {
        let status = store.status(of: bot)

        HStack(spacing: 14) {
            LiveAvatar(bot: bot, status: status)
            VStack(alignment: .leading, spacing: 3) {
                Text(bot.name).font(.headline)
                Text(bot.role).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                StatusLabel(status).padding(.top, 2)
            }
        }
    }
}
