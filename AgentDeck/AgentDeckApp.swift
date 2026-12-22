import SwiftUI

@main
struct AgentDeckApp: App {
    @State private var store = AppStore(service: DemoAgentService())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(.primary)
        }
    }
}
