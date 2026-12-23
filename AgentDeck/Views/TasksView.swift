import SwiftUI

struct TasksView: View {
    private enum Section: Hashable { case activity, routines }

    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @State private var section = Section.activity
    @State private var isAddingRoutine = false
    @State private var editing: Routine?

    var body: some View {
        @Bindable var store = store

        NavigationStack {
            List {
                switch section {
                case .activity:
                    ForEach(store.jobs) { job in
                        Button { router.open(bot: job.botID) } label: { JobRow(job: job) }
                            .listSectionSeparator(.hidden, edges: .top)
                    }
                case .routines:
                    ForEach($store.routines) { $routine in
                        RoutineRow(routine: $routine) { editing = routine }
                            .listSectionSeparator(.hidden, edges: .top)
                            .swipeActions(edge: .leading) {
                                Button("Run Now", systemImage: "play.fill") { store.runNow(routine.id) }
                                    .disabled(!store.canRun(routine))
                            }
                    }
                    .onDelete { offsets in
                        store.routines.remove(atOffsets: offsets)
                        store.save()
                    }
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
            .toolbar {
                if section == .routines {
                    Button("New Routine", systemImage: "plus") { isAddingRoutine = true }
                        .disabled(store.bots.isEmpty)
                        .accessibilityIdentifier("newRoutine")
                }
            }
            .sheet(isPresented: $isAddingRoutine) { RoutineEditorView(routine: nil) }
            .sheet(item: $editing) { RoutineEditorView(routine: $0) }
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
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onEdit) { summary }
                .buttonStyle(.plain)
                .accessibilityIdentifier("routine-\(routine.title)")
            Toggle("On", isOn: $routine.isOn).labelsHidden().tint(.green)
        }
        .padding(.vertical, 8)
    }

    private var summary: some View {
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
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}

private struct RoutineEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let isNew: Bool
    @State private var routine: Routine

    init(routine: Routine?) {
        isNew = routine == nil
        _routine = State(initialValue: routine ?? Routine(botID: UUID(), title: "", time: .now, repeats: .daily))
    }

    private var isValid: Bool {
        store.bot(routine.botID) != nil && !routine.title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What should it do?", text: $routine.title, axis: .vertical).accessibilityIdentifier("routineTitle")
                    Picker("Bot", selection: $routine.botID) {
                        if store.bot(routine.botID) == nil { Text("Choose").tag(routine.botID) }
                        ForEach(store.bots) { Text($0.name).tag($0.id) }
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    Picker("Repeat", selection: $routine.repeats) {
                        ForEach(Routine.Repeat.allCases) { Text($0.title).tag($0) }
                    }
                    DatePicker("Time", selection: $routine.time, displayedComponents: .hourAndMinute)
                }
                .listRowBackground(Color.card)
                if !isNew { runs.listRowBackground(Color.card) }
            }
            .canvasList()
            .navigationTitle(isNew ? Text("New Routine") : Text("Edit Routine"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        store.save(routine)
                        dismiss()
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("saveRoutine")
                }
            }
            .onAppear {
                if isNew, store.bot(routine.botID) == nil, let first = store.bots.first { routine.botID = first.id }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var runs: some View {
        Section("Recent Runs") {
            if routine.runs.isEmpty { Text("Not run yet").foregroundStyle(.secondary) }
            ForEach(routine.runs.prefix(10), id: \.self) { date in
                Label {
                    Text(date, format: .dateTime.weekday().day().month().hour().minute())
                } icon: {
                    Image(systemName: "checkmark.circle")
                }
            }
        }
    }
}
