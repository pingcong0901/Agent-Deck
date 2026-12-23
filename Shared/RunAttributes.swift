import ActivityKit
import Foundation

/// What the Lock Screen and Dynamic Island show while a bot works.
/// Text arrives already translated by the app.
nonisolated struct RunAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var status: String
        var isWaiting: Bool
    }

    var botID: UUID
    var botName: String
    var symbol: String
    var task: String
    var startedAt: Date

    /// Opens the bot's conversation.
    var url: URL { URL(string: "agentdeck://bot/\(botID.uuidString)")! }
}
