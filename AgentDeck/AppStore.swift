import Foundation
import Observation

@Observable
final class AppStore {
    var bots = DemoData.bots
    var devices = DemoData.devices
    var jobs = DemoData.jobs
    var routines = DemoData.routines
    private(set) var conversations = DemoData.conversations

    private let service: AgentService
    @ObservationIgnored private var runs: [Bot.ID: Task<Void, Never>] = [:]

    init(service: AgentService) {
        self.service = service
    }

    // MARK: Lookups

    func bot(_ id: Bot.ID) -> Bot? { bots.first { $0.id == id } }
    func device(_ id: Device.ID) -> Device? { devices.first { $0.id == id } }
    func messages(for id: Bot.ID) -> [Message] { conversations[id] ?? [] }

    func status(of bot: Bot) -> BotStatus {
        if bot.isPaused { return .paused }
        guard device(bot.deviceID)?.isOnline == true else { return .offline }
        switch jobs.first(where: { $0.botID == bot.id })?.state {
        case .running: return .running
        case .waiting: return .waiting
        default: return .idle
        }
    }

    var waitingCount: Int { jobs.count { $0.state == .waiting } }

    // MARK: Conversation

    func send(_ text: String, to id: Bot.ID) {
        guard let bot = bot(id), status(of: bot) == .idle else { return }
        append(.user(text), to: id)
        jobs.insert(Job(botID: id, title: text, date: .now, state: .running), at: 0)
        follow(service.start(prompt: text, bot: bot), for: id)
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
    }

    func setChanges(_ messageID: Message.ID, to state: ChangeSet.State, for id: Bot.ID) {
        update(messageID, in: id) { content in
            guard case .changes(var changes) = content else { return }
            changes.state = state
            content = .changes(changes)
        }
    }

    // MARK: Bots and devices

    func save(_ bot: Bot) {
        if let index = bots.firstIndex(where: { $0.id == bot.id }) {
            if bot.isPaused, !bots[index].isPaused { stopIfBusy(bot.id) }
            bots[index] = bot
        } else {
            bots.insert(bot, at: 0)
        }
    }

    func deleteBot(_ id: Bot.ID) {
        stopIfBusy(id)
        bots.removeAll { $0.id == id }
        jobs.removeAll { $0.botID == id }
        routines.removeAll { $0.botID == id }
        conversations[id] = nil
    }

    /// Bots keep their settings and show as offline until they are moved to another device.
    func disconnect(_ id: Device.ID) {
        for bot in bots where bot.deviceID == id { stopIfBusy(bot.id) }
        devices.removeAll { $0.id == id }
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
                case .step(let title): append(.step(Step(title: title)), to: id)
                case .text(let text): append(.bot(text), to: id)
                case .changes(let changes): append(.changes(changes), to: id)
                case .approval(let approval):
                    append(.approval(approval), to: id)
                    isWaiting = true
                }
            }
            if Task.isCancelled { return }
            setJob(isWaiting ? .waiting : .done, for: id)
            runs[id] = nil
        }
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
