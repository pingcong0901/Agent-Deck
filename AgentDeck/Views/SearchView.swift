import SwiftUI

struct SearchView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""

    private var bots: [Bot] {
        store.bots.filter { $0.name.localizedStandardContains(query) || $0.role.localizedStandardContains(query) }
    }

    private var jobs: [Job] {
        store.jobs.filter { $0.title.localizedStandardContains(query) }
    }

    private var projects: [Project] {
        store.projects.filter { $0.name.localizedStandardContains(query) || $0.repository.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !bots.isEmpty {
                    Section("Bots") {
                        ForEach(bots) { bot in Button { router.open(bot: bot.id) } label: { BotRow(bot: bot) } }
                    }
                }
                if !jobs.isEmpty {
                    Section("Tasks") {
                        ForEach(jobs) { job in Button { router.open(bot: job.botID) } label: { JobRow(job: job) } }
                    }
                }
                if !projects.isEmpty {
                    Section("Projects") {
                        ForEach(projects) { project in
                            NavigationLink(value: ProjectRoute.project(project.id)) { ProjectRow(project: project) }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .background(Color.canvas)
            .overlay {
                if query.isEmpty {
                    ContentUnavailableView("Search bots, tasks and projects", systemImage: "magnifyingglass")
                } else if bots.isEmpty, jobs.isEmpty, projects.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .mainPage("Search")
            .projectDestinations()
            .searchable(text: $query, placement: sizeClass == .regular ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: Text("Bots, tasks and projects"))
        }
    }
}
