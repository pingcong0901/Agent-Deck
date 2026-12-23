import SwiftUI

@main
struct AgentDeckApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let store = AppStore.shared
    private let router = Router.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
                .tint(.primary)
                .onOpenURL { router.open($0) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { store.save() }
        }
    }
}
