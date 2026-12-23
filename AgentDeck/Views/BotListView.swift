import SwiftUI

struct BotListView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        @Bindable var router = router

        // List and conversation side by side on iPad, one after the other on iPhone.
        // A collapsed split view would bring the tab bar back whenever a page above the conversation closes.
        if sizeClass == .regular {
            NavigationSplitView(preferredCompactColumn: $router.column) {
                list
            } detail: {
                NavigationStack { page }
            }
        } else {
            NavigationStack {
                list.navigationDestination(isPresented: isPageOpen) { page }
            }
        }
    }

    private var isPageOpen: Binding<Bool> {
        Binding(get: { router.column == .detail }, set: { router.column = $0 ? .detail : .sidebar })
    }

    @ViewBuilder
    private var page: some View {
        switch router.page {
        case .bot(let id): ChatView(botID: id).id(id)
        case .newBot: BotEditorView(bot: nil)
        case .settings: SettingsView()
        case nil: ContentUnavailableView("Choose a bot", systemImage: "square.stack")
        }
    }

    private var list: some View {
        List(store.bots) { bot in
            let isSelected = sizeClass == .regular && router.page == .bot(bot.id)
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
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Settings", systemImage: "person") { router.open(.settings) }
                    .accessibilityIdentifier("settings")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("New Bot", systemImage: "plus") { router.open(.newBot) }
                    .accessibilityIdentifier("newBot")
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No bots yet", systemImage: "square.stack")
        } description: {
            Text("Create a bot and give it something to do.")
        } actions: {
            Button("New Bot") { router.open(.newBot) }.primaryCapsule()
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
