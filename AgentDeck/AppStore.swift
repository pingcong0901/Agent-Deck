import Foundation
import Observation
import OSLog

/// Something went wrong that the user should know about.
enum Problem {
    case save, load, attachment, file

    var title: LocalizedStringResource {
        switch self {
        case .save: "Could not save"
        case .load: "Could not open your saved data"
        case .attachment: "Could not add the attachment"
        case .file: "Could not read the file"
        }
    }

    var message: LocalizedStringResource {
        switch self {
        case .save: "Your latest changes may be lost. Free up space on this device and try again."
        case .load: "You are seeing sample data. The original file is kept on this device."
        case .attachment: "Check that the file is available on this device and try again."
        case .file: "Only text files can be imported."
        }
    }
}

@Observable
final class AppStore {
    static let shared = AppStore(service: DemoAgentService())

    var bots: [Bot] = []
    var devices: [Device] = []
    var projects: [Project] = []
    var tools: [ToolLink] = []
    var routines: [Routine] = []
    /// USER.md, shared by every bot.
    var userFile = BotFile(name: BotFile.user, text: "")
    private(set) var jobs: [Job] = []
    private(set) var pullRequests: [PullRequest] = []
    private(set) var history: [SavedConversation] = []
    private(set) var conversations: [Bot.ID: [Message]] = [:]

    var problem: Problem?

    private let service: AgentService
    @ObservationIgnored private var canSave = true
    @ObservationIgnored private let log = Logger(subsystem: "AgentDeck", category: "Storage")
    @ObservationIgnored private var runs: [Bot.ID: Task<Void, Never>] = [:]
    @ObservationIgnored private var liveRuns: [Bot.ID: String] = [:]

    init(service: AgentService) {
        self.service = service
        if UserDefaults.standard.bool(forKey: "resetData") { Storage.erase() }
        apply(loadState())
        // A run cannot continue after a relaunch.
        for job in jobs where job.state == .running { stop(job.botID) }
        Task { await LiveRun.endAll() }
    }

    // MARK: Saving

    private func loadState() -> SavedState {
        do {
            return try Storage.load() ?? DemoData.state
        } catch {
            log.error("Could not load: \(error.localizedDescription)")
            problem = .load
            do {
                try Storage.setAsideUnreadableState()
            } catch {
                log.error("Could not set the file aside: \(error.localizedDescription)")
                // Saving now would overwrite the only copy.
                canSave = false
            }
            return DemoData.state
        }
    }

    func save() {
        guard canSave else {
            problem = .save
            return
        }
        do {
            try Storage.save(SavedState(
                bots: bots, devices: devices, projects: projects, tools: tools, jobs: jobs, routines: routines,
                pullRequests: pullRequests, conversations: conversations, history: history, userFile: userFile
            ))
        } catch {
            log.error("Could not save: \(error.localizedDescription)")
            problem = .save
        }
    }

    func resetToSampleData() {
        for bot in bots { stopIfBusy(bot.id) }
        Storage.erase()
        canSave = true
        apply(DemoData.state)
        save()
    }

    private func apply(_ state: SavedState) {
        bots = state.bots
        devices = state.devices
        projects = state.projects
        tools = state.tools
        jobs = state.jobs
        routines = state.routines
        pullRequests = state.pullRequests
        conversations = state.conversations
        history = state.history
        userFile = state.userFile
    }

    // MARK: Lookups

    func bot(_ id: Bot.ID) -> Bot? { bots.first { $0.id == id } }
    func device(_ id: Device.ID) -> Device? { devices.first { $0.id == id } }
    func project(_ id: Project.ID) -> Project? { projects.first { $0.id == id } }
    func messages(for id: Bot.ID) -> [Message] { conversations[id] ?? [] }
    func bots(in id: Project.ID) -> [Bot] { bots.filter { $0.projectID == id } }

    func device(of bot: Bot) -> Device? {
        project(bot.projectID).flatMap { device($0.deviceID) }
    }

    func status(of bot: Bot) -> BotStatus {
        if bot.isPaused { return .paused }
        guard device(of: bot)?.isOnline == true else { return .offline }
        switch jobs.first(where: { $0.botID == bot.id })?.state {
        case .running: return .running
        case .waiting: return .waiting
        default: return .idle
        }
    }

    var waitingCount: Int { jobs.count { $0.state == .waiting } }

    // MARK: Conversation

    func send(_ text: String, attachments: [Attachment] = [], to id: Bot.ID) {
        begin(text, content: .user(text, attachments), for: id)
    }

    private func begin(_ text: String, content: Message.Content, for id: Bot.ID) {
        guard let bot = bot(id), status(of: bot) == .idle else { return }
        append(content, to: id)
        jobs.insert(Job(botID: id, title: text, date: .now, state: .running), at: 0)
        liveRuns[id] = LiveRun.start(botID: id, botName: bot.name, symbol: bot.symbol, task: text, status: String(localized: "Working"))
        let team = bot.isLead ? bots.filter { !$0.isLead && status(of: $0) == .idle } : []
        follow(service.start(prompt: text, bot: bot, team: team), for: id)
    }

    func decide(_ messageID: Message.ID, allow: Bool, for id: Bot.ID) {
        guard let bot = bot(id) else { return }
        update(messageID, in: id) { content in
            guard case .approval(var approval) = content, approval.state == .pending else { return }
            approval.state = allow ? .allowed : .denied
            content = .approval(approval)
        }
        setJob(.running, for: id)
        follow(service.resume(allowed: allow, bot: bot), for: id)
    }

    func stop(_ id: Bot.ID) {
        runs.removeValue(forKey: id)?.cancel()
        finishSteps(in: id, as: .stopped)
        for message in messages(for: id) {
            update(message.id, in: id) { content in
                guard case .approval(var approval) = content, approval.state == .pending else { return }
                approval.state = .denied
                content = .approval(approval)
            }
        }
        setJob(.stopped, for: id)
        endLiveRun(for: id, status: String(localized: "Stopped"))
    }

    /// Puts the current conversation away and starts an empty one.
    func startNewConversation(with id: Bot.ID) {
        stopIfBusy(id)
        let messages = messages(for: id)
        guard let first = messages.first else { return }
        let title = messages.lazy.compactMap(\.promptText).first ?? ""
        history.insert(SavedConversation(botID: id, title: title, date: first.date, messages: messages), at: 0)
        conversations[id] = []
        save()
    }

    func reopen(_ saved: SavedConversation) {
        startNewConversation(with: saved.botID)
        conversations[saved.botID] = saved.messages
        history.removeAll { $0.id == saved.id }
        save()
    }

    func deleteHistory(_ saved: SavedConversation) {
        history.removeAll { $0.id == saved.id }
        save()
    }

    // MARK: Changes and pull requests

    func discardChanges(_ messageID: Message.ID, for id: Bot.ID) {
        setChanges(messageID, to: .discarded, for: id)
    }

    func createPullRequest(from messageID: Message.ID, for id: Bot.ID) {
        guard let bot = bot(id), let changes = setChanges(messageID, to: .accepted, for: id) else { return }
        let number = (pullRequests.map(\.number).max() ?? 0) + 1
        pullRequests.insert(PullRequest(projectID: bot.projectID, botID: id, number: number, changes: changes), at: 0)
        save()
    }

    func setPullRequest(_ id: PullRequest.ID, to state: PullRequest.State) {
        guard let index = pullRequests.firstIndex(where: { $0.id == id }) else { return }
        pullRequests[index].state = state
        save()
    }

    @discardableResult
    private func setChanges(_ messageID: Message.ID, to state: ChangeSet.State, for id: Bot.ID) -> ChangeSet? {
        var result: ChangeSet?
        update(messageID, in: id) { content in
            guard case .changes(var changes) = content else { return }
            changes.state = state
            content = .changes(changes)
            result = changes
        }
        return result
    }

    // MARK: Bots, projects, devices and routines

    func save(_ bot: Bot) {
        if let index = bots.firstIndex(where: { $0.id == bot.id }) {
            if bot.isPaused, !bots[index].isPaused { stopIfBusy(bot.id) }
            bots[index] = bot
        } else {
            bots.insert(bot, at: 0)
        }
        save()
    }

    /// Changes a bot without writing to disk, for edits on every keystroke.
    func update(_ bot: Bot) {
        guard let index = bots.firstIndex(where: { $0.id == bot.id }) else { return }
        bots[index] = bot
    }

    func deleteBot(_ id: Bot.ID) {
        stopIfBusy(id)
        bots.removeAll { $0.id == id }
        jobs.removeAll { $0.botID == id }
        routines.removeAll { $0.botID == id }
        history.removeAll { $0.botID == id }
        conversations[id] = nil
        save()
    }

    func save(_ project: Project) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
        } else {
            projects.append(project)
        }
        save()
    }

    /// Only for projects that no bot uses.
    func deleteProject(_ id: Project.ID) {
        guard bots(in: id).isEmpty else { return }
        projects.removeAll { $0.id == id }
        pullRequests.removeAll { $0.projectID == id }
        save()
    }

    /// Bots and projects stay and show as offline until they move to another device.
    func disconnect(_ id: Device.ID) {
        for bot in bots where device(of: bot)?.id == id { stopIfBusy(bot.id) }
        devices.removeAll { $0.id == id }
        save()
    }

    func deleteTool(_ id: ToolLink.ID) {
        tools.removeAll { $0.id == id }
        for index in bots.indices { bots[index].toolIDs.remove(id) }
        save()
    }

    func save(_ routine: Routine) {
        if let index = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[index] = routine
        } else {
            routines.append(routine)
        }
        save()
    }

    func canRun(_ routine: Routine) -> Bool {
        bot(routine.botID).map { status(of: $0) == .idle } ?? false
    }

    func runNow(_ id: Routine.ID) {
        guard let index = routines.firstIndex(where: { $0.id == id }), canRun(routines[index]) else { return }
        routines[index].runs.insert(.now, at: 0)
        send(routines[index].title, to: routines[index].botID)
    }

    // MARK: Private

    private func stopIfBusy(_ id: Bot.ID) {
        if let state = jobs.first(where: { $0.botID == id })?.state, state == .running || state == .waiting {
            stop(id)
        }
    }

    private func follow(_ events: AsyncStream<AgentEvent>, for id: Bot.ID) {
        runs[id]?.cancel()
        runs[id] = Task {
            var isWaiting = false
            for await event in events {
                if Task.isCancelled { return }
                finishSteps(in: id, as: .done)
                switch event {
                case .step(let title, let detail):
                    append(.step(Step(title: title, detail: detail)), to: id)
                    await updateLiveRun(for: id, status: title, isWaiting: false)
                case .text(let text):
                    append(.bot(text), to: id)
                case .delegate(let member, let task):
                    append(.delegation(to: member, task), to: id)
                    begin(task, content: .assigned(by: id, task), for: member)
                case .changes(let changes):
                    append(.changes(changes), to: id)
                case .approval(let approval):
                    append(.approval(approval), to: id)
                    isWaiting = true
                }
            }
            if Task.isCancelled { return }
            finishSteps(in: id, as: .done)
            setJob(isWaiting ? .waiting : .done, for: id)
            runs[id] = nil
            save()
            await announceEnd(of: id, isWaiting: isWaiting)
        }
    }

    private func announceEnd(of id: Bot.ID, isWaiting: Bool) async {
        guard let bot = bot(id) else { return }
        let status = String(localized: isWaiting ? BotStatus.waiting.title : JobState.done.title)
        if isWaiting {
            await updateLiveRun(for: id, status: status, isWaiting: true)
        } else {
            endLiveRun(for: id, status: status)
        }
        await Notifier.post(title: bot.name, body: status)
    }

    private func updateLiveRun(for id: Bot.ID, status: String, isWaiting: Bool) async {
        guard let run = liveRuns[id] else { return }
        await LiveRun.update(run, status: status, isWaiting: isWaiting)
    }

    private func endLiveRun(for id: Bot.ID, status: String) {
        guard let run = liveRuns.removeValue(forKey: id) else { return }
        Task { await LiveRun.end(run, status: status) }
    }

    private func append(_ content: Message.Content, to id: Bot.ID) {
        conversations[id, default: []].append(Message(content: content))
    }

    private func update(_ messageID: Message.ID, in id: Bot.ID, _ change: (inout Message.Content) -> Void) {
        guard let index = conversations[id]?.firstIndex(where: { $0.id == messageID }) else { return }
        change(&conversations[id]![index].content)
    }

    private func finishSteps(in id: Bot.ID, as state: Step.State) {
        for message in messages(for: id) {
            update(message.id, in: id) { content in
                guard case .step(var step) = content, step.state == .running else { return }
                step.state = state
                content = .step(step)
            }
        }
    }

    private func setJob(_ state: JobState, for id: Bot.ID) {
        guard let index = jobs.firstIndex(where: { $0.botID == id }) else { return }
        jobs[index].state = state
    }
}

extension Message {
    /// The text of a request, whoever sent it.
    var promptText: String? {
        switch content {
        case .user(let text, _), .assigned(_, let text): text
        default: nil
        }
    }
}
