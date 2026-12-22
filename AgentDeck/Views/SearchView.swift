import SwiftUI

struct SearchView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""

    private var bots: [Bot] {
        store.bots.filter { $0.name.localizedStandardContains(query) || $0.role.localizedStandardContains(query) }
    }

    private var jobs: [Job] {
        store.jobs.filter { $0.title.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !bots.isEmpty {
                    Section("Bots") {
                        ForEach(bots) { bot in NavigationLink(value: bot.id) { BotRow(bot: bot) } }
                    }
                }
                if !jobs.isEmpty {
                    Section("Tasks") {
                        ForEach(jobs) { job in NavigationLink(value: job.botID) { JobRow(job: job) } }
                    }
                }
            }
            .listStyle(.plain)
            .background(Color.canvas)
            .overlay {
                if query.isEmpty {
                    ContentUnavailableView("Search bots and tasks", systemImage: "magnifyingglass")
                } else if bots.isEmpty, jobs.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Search")
            .navigationDestination(for: Bot.ID.self) { ChatView(botID: $0) }
            .searchable(text: $query, prompt: Text("Bots and tasks"))
        }
    }
}
