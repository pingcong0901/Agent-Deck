import Foundation
import Observation
import SwiftUI

/// Where the user is. Lets notifications, Siri and the Lock Screen open a bot.
@Observable
final class Router {
    static let shared = Router()

    enum Section: Hashable { case bots, tasks, projects, connections, search }
    enum Page: Hashable { case bot(Bot.ID), newBot, settings }

    var section = Section.bots
    private(set) var page: Page?
    /// What an iPhone shows: the list or the page. iPad shows both.
    var column = NavigationSplitViewColumn.sidebar

    func open(_ page: Page) {
        section = .bots
        self.page = page
        column = .detail
    }

    func open(bot id: Bot.ID) { open(.bot(id)) }

    func close() {
        page = nil
        column = .sidebar
    }

    func open(_ url: URL) {
        guard url.scheme == "agentdeck", url.host() == "bot", let id = UUID(uuidString: url.lastPathComponent) else { return }
        open(bot: id)
    }
}
