import Foundation

/// One thing a bot reports back while it works.
enum AgentEvent {
    case step(String, detail: String)
    case text(String)
    /// A lead bot hands part of the work to another bot.
    case delegate(to: Bot.ID, String)
    /// Ends the stream: the run waits until `resume` is called.
    case approval(Approval)
    case changes(ChangeSet)
}

/// The seam between the interface and the backend.
/// The real implementation will talk to the relay; the UI does not need to change.
protocol AgentService {
    /// `team` holds the bots a lead can hand work to. It is empty for other bots.
    func start(prompt: String, bot: Bot, team: [Bot]) -> AsyncStream<AgentEvent>
    func resume(allowed: Bool, bot: Bot) -> AsyncStream<AgentEvent>
}

/// Plays a scripted run. Nothing leaves the device.
struct DemoAgentService: AgentService {
    func start(prompt: String, bot: Bot, team: [Bot]) -> AsyncStream<AgentEvent> {
        var events: [AgentEvent] = [
            .step(String(localized: "Reading its files"), detail: bot.files.map(\.name).joined(separator: "\n") + "\n" + BotFile.user),
        ]
        if !team.isEmpty {
            events.append(.step(String(localized: "Splitting up the work"), detail: team.map(\.name).joined(separator: "\n")))
            events += team.prefix(2).map { .delegate(to: $0.id, prompt) }
            events.append(.text(String(localized: "I handed this to the team. Open a card to follow the work.")))
            return play(events)
        }
        events.append(.step(String(localized: "Planning the change"), detail: "src/auth/session.ts\ntests/session.test.ts"))
        if bot.approval == .ask {
            events.append(.approval(Approval(title: String(localized: "Run the tests"), command: "npm test")))
        } else {
            events += finishing
        }
        return play(events)
    }

    func resume(allowed: Bool, bot: Bot) -> AsyncStream<AgentEvent> {
        play(allowed ? finishing : [.text(String(localized: "Okay, I won’t run that. Tell me how you’d like to continue."))])
    }

    private var finishing: [AgentEvent] {
        [
            .step(String(localized: "Running the tests"), detail: "$ npm test\n\n✓ returns an active session\n✓ drops expired sessions\n\n2 passed"),
            .text(String(localized: "Finished. All tests pass and the changes are ready for you to review.")),
            .changes(DemoData.changeSet),
        ]
    }

    private func play(_ events: [AgentEvent]) -> AsyncStream<AgentEvent> {
        AsyncStream { continuation in
            let task = Task {
                for event in events {
                    try? await Task.sleep(for: .seconds(0.9))
                    if Task.isCancelled { break }
                    continuation.yield(event)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
