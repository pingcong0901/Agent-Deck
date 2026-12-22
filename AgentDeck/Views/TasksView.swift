import SwiftUI

struct TasksView: View {
    private enum Section: Hashable { case activity, routines }

    @Environment(AppStore.self) private var store
    @State private var section = Section.activity
    @State private var isAddingRoutine = false

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            List {
                switch section {
                case .activity:
                    ForEach(store.jobs) { job in
                        NavigationLink(value: job.botID) { JobRow(job: job) }
                            .listSectionSeparator(.hidden, edges: .top)
                    }
                case .routines:
                    ForEach($store.routines) { RoutineRow(routine: $0).listSectionSeparator(.hidden, edges: .top) }
                        .onDelete { store.routines.remove(atOffsets: $0) }
                }
            }
            .listStyle(.plain)
            .overlay { emptyState }
            .background(Color.canvas)
            .safeAreaInset(edge: .top) {
                Picker("Tasks", selection: $section) {
                    Text("Activity").tag(Section.activity)
                    Text("Routines").tag(Section.routines)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .navigationTitle("Tasks")
            .navigationDestination(for: Bot.ID.self) { ChatView(botID: $0) }
            .toolbar {
                if section == .routines {
                    Button("New Routine", systemImage: "plus") { isAddingRoutine = true }
                        .disabled(store.bots.isEmpty)
                        .accessibilityIdentifier("newRoutine")
                }
            }
            .sheet(isPresented: $isAddingRoutine) { RoutineEditorView() }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if section == .activity, store.jobs.isEmpty {
            ContentUnavailableView("No tasks yet", systemImage: "checklist", description: Text("Tasks you give your bots appear here."))
        } else if section == .routines, store.routines.isEmpty {
            ContentUnavailableView("No routines yet", systemImage: "clock", description: Text("Let a bot do something on a schedule."))
        }
    }
}

struct JobRow: View {
    @Environment(AppStore.self) private var store
    let job: Job

    var body: some View {
        HStack(spacing: 14) {
            BotAvatar(symbol: store.bot(job.botID)?.symbol ?? "square.stack", size: 42)
            VStack(alignment: .leading, spacing: 5) {
                Text(job.title).font(.body.weight(.medium)).lineLimit(2)
                HStack(spacing: 8) {
                    StatusLabel(job.state)
                    Text(job.date, format: .relative(presentation: .named)).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

private struct RoutineRow: View {
    @Environment(AppStore.self) private var store
    @Binding var routine: Routine

    var body: some View {
        Toggle(isOn: $routine.isOn) {
            HStack(spacing: 14) {
                BotAvatar(symbol: store.bot(routine.botID)?.symbol ?? "clock", size: 42)
                VStack(alignment: .leading, spacing: 5) {
                    Text(routine.title).font(.body.weight(.medium))
                    HStack(spacing: 6) {
                        Text(routine.repeats.title)
                        Text(routine.time, format: .dateTime.hour().minute())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .tint(.green)
        .padding(.vertical, 8)
    }
}

private struct RoutineEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var botID: Bot.ID?
    @State private var time = Date.now
    @State private var repeats = Routine.Repeat.daily

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What should it do?", text: $title, axis: .vertical).accessibilityIdentifier("routineTitle")
                    Picker("Bot", selection: $botID) {
                        ForEach(store.bots) { Text($0.name).tag(Optional($0.id)) }
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    Picker("Repeat", selection: $repeats) {
                        ForEach(Routine.Repeat.allCases) { Text($0.title).tag($0) }
                    }
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                }
                .listRowBackground(Color.card)
            }
            .canvasList()
            .navigationTitle("New Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        if let botID { store.routines.append(Routine(botID: botID, title: title, time: time, repeats: repeats)) }
                        dismiss()
                    }
                    .disabled(botID == nil || title.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("saveRoutine")
                }
            }
            .onAppear { botID = botID ?? store.bots.first?.id }
        }
        .presentationDetents([.medium, .large])
    }
}
