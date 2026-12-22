import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false

    var body: some View {
        TabView {
            Tab("Bots", systemImage: "square.stack") { BotListView() }
            Tab("Tasks", systemImage: "checklist") { TasksView() }
                .badge(store.waitingCount)
            Tab("Devices", systemImage: "laptopcomputer.and.iphone") { DevicesView() }
            Tab(role: .search) { SearchView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .fullScreenCover(isPresented: .init(get: { !hasSeenWelcome }, set: { hasSeenWelcome = !$0 })) {
            WelcomeView { hasSeenWelcome = true }
        }
    }
}

struct WelcomeView: View {
    let onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                Text("Your agents,\nin your pocket.")
                    .font(.largeTitle.bold())
                    .padding(.top, 72)
                feature("square.stack", "A bot for every job", "Give each one a role, a project and its own tools.")
                feature("checkmark.shield", "You stay in charge", "Approve important actions and review every change.")
                feature("key", "Your own accounts", "Bots use the tools you already signed in to, on your devices.")
            }
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.canvas)
        .safeAreaInset(edge: .bottom) {
            Button(action: onContinue) {
                Text("Get Started").fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .controlSize(.extraLarge)
            .primaryCapsule()
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .accessibilityIdentifier("getStarted")
        }
    }

    private func feature(_ symbol: String, _ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 18) {
            BotAvatar(symbol: symbol)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}
