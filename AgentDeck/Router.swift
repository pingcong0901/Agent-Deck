import Foundation
import Observation
import SwiftUI

/// Where the user is. Lets notifications, Siri and the Lock Screen open a bot.
@Observable
final class Router {
    static let shared = Router()

    enum Section: Hashable { case bots, tasks, projects, connections, search }

    var section = Section.bots
    var botID: Bot.ID?
    /// What an iPhone shows: the list or the conversation. iPad shows both.
    var column = NavigationSplitViewColumn.sidebar

    func open(bot id: Bot.ID) {
        section = .bots
        botID = id
        column = .detail
    }

    func open(_ url: URL) {
        guard url.scheme == "agentdeck", url.host() == "bot", let id = UUID(uuidString: url.lastPathComponent) else { return }
        open(bot: id)
    }
}
