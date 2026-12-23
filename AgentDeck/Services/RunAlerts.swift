import ActivityKit
import Foundation
import OSLog
import UserNotifications

/// Shows a run on the Lock Screen and in the Dynamic Island.
nonisolated enum LiveRun {
    static func start(botID: UUID, botName: String, symbol: String, task: String, status: String) -> String? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            Logger(subsystem: "AgentDeck", category: "LiveRun").notice("Live Activities are turned off")
            return nil
        }
        let attributes = RunAttributes(botID: botID, botName: botName, symbol: symbol, task: task, startedAt: .now)
        let content = ActivityContent(state: RunAttributes.ContentState(status: status, isWaiting: false), staleDate: nil)
        do {
            return try Activity.request(attributes: attributes, content: content).id
        } catch {
            Logger(subsystem: "AgentDeck", category: "LiveRun").error("Could not start: \(error, privacy: .public)")
            return nil
        }
    }

    static func update(_ id: String, status: String, isWaiting: Bool) async {
        for activity in Activity<RunAttributes>.activities where activity.id == id {
            await activity.update(ActivityContent(state: RunAttributes.ContentState(status: status, isWaiting: isWaiting), staleDate: nil))
        }
    }

    static func end(_ id: String, status: String) async {
        for activity in Activity<RunAttributes>.activities where activity.id == id {
            let content = ActivityContent(state: RunAttributes.ContentState(status: status, isWaiting: false), staleDate: nil)
            await activity.end(content, dismissalPolicy: .after(.now + 8))
        }
    }

    /// Runs do not survive a relaunch, so neither should their activities.
    static func endAll() async {
        for activity in Activity<RunAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

/// Local notifications. iOS hides them while the app is open.
nonisolated enum Notifier {
    static let settingKey = "notifications"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func post(title: String, body: String) async {
        guard UserDefaults.standard.bool(forKey: settingKey) else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
