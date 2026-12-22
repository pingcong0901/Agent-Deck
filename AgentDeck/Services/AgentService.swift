import Foundation

/// One thing a bot reports back while it works.
enum AgentEvent {
    case step(String)
    case text(String)
    /// Ends the stream: the run waits until `resume` is called.
    case approval(Approval)
    case changes(ChangeSet)
}

/// The seam between the interface and the backend.
/// The real implementation will talk to the relay; the UI does not need to change.
protocol AgentService {
    func start(prompt: String, bot: Bot) -> AsyncStream<AgentEvent>
    func resume(allowed: Bool, bot: Bot) -> AsyncStream<AgentEvent>
}

/// Plays a scripted run. Nothing leaves the phone.
struct DemoAgentService: AgentService {
    func start(prompt: String, bot: Bot) -> AsyncStream<AgentEvent> {
        var events: [AgentEvent] = [
            .step(String(localized: "Reading the project")),
            .step(String(localized: "Planning the change")),
        ]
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
            .step(String(localized: "Running the tests")),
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
