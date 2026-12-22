import SwiftUI

struct BotListView: View {
    @Environment(AppStore.self) private var store
    @State private var isAdding = false
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack {
            List(store.bots) { bot in
                NavigationLink(value: bot.id) { BotRow(bot: bot) }
                    .listRowInsets(.init(top: 14, leading: 20, bottom: 14, trailing: 20))
                    .listSectionSeparator(.hidden, edges: .top)
                    .accessibilityIdentifier("bot-\(bot.name)")
            }
            .listStyle(.plain)
            .overlay {
                if store.bots.isEmpty {
                    ContentUnavailableView {
                        Label("No bots yet", systemImage: "square.stack")
                    } description: {
                        Text("Create a bot and give it something to do.")
                    } actions: {
                        Button("New Bot") { isAdding = true }.primaryCapsule()
                    }
                }
            }
            .background(Color.canvas)
            .navigationTitle("Bots")
            .navigationDestination(for: Bot.ID.self) { ChatView(botID: $0) }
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
            .sheet(isPresented: $isAdding) { BotEditorView(bot: nil) }
            .sheet(isPresented: $isShowingSettings) { SettingsView() }
        }
    }
}

struct BotRow: View {
    @Environment(AppStore.self) private var store
    let bot: Bot

    var body: some View {
        HStack(spacing: 14) {
            BotAvatar(symbol: bot.symbol)
            VStack(alignment: .leading, spacing: 3) {
                Text(bot.name).font(.headline)
                Text(bot.role).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                StatusLabel(store.status(of: bot)).padding(.top, 2)
            }
        }
    }
}
