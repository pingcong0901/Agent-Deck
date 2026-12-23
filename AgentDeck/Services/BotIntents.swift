import AppIntents

/// Lets Siri and the Shortcuts app give a bot something to do.
nonisolated struct AskBotIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask a Bot"
    static let description = IntentDescription("Gives one of your bots a task.")
    static let openAppWhenRun = true

    @Parameter(title: "Bot") var bot: BotEntity
    @Parameter(title: "Task") var task: String

    func perform() async throws -> some IntentResult {
        await Self.ask(bot.id, task)
        return .result()
    }

    @MainActor
    private static func ask(_ id: UUID, _ task: String) {
        AppStore.shared.send(task, to: id)
        Router.shared.open(bot: id)
    }
}

nonisolated struct BotEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Bot")
    static let defaultQuery = BotQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

nonisolated struct BotQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [BotEntity] {
        await all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [BotEntity] {
        await all()
    }

    @MainActor
    private func all() -> [BotEntity] {
        AppStore.shared.bots.map { BotEntity(id: $0.id, name: $0.name) }
    }
}
