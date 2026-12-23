import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.section) {
            Tab("Bots", systemImage: "square.stack", value: Router.Section.bots) { BotListView() }
            Tab("Tasks", systemImage: "checklist", value: Router.Section.tasks) { TasksView() }
                .badge(store.waitingCount)
            Tab("Projects", systemImage: "folder", value: Router.Section.projects) { ProjectsView() }
            Tab("Connections", systemImage: "point.3.connected.trianglepath.dotted", value: Router.Section.connections) { ConnectionsView() }
            Tab(value: Router.Section.search, role: .search) { SearchView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .problemAlert(store)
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
                feature("square.stack", "A bot for every job", "Shape its role and personality with AGENT.md and SOUL.md.")
                feature("checkmark.shield", "You stay in charge", "Approve important actions and review every change.")
                feature("key", "Your own accounts", "Bots use the tools you already signed in to, on your devices.")
            }
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableWidth()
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
            .readableWidth()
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
