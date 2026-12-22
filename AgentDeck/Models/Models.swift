import Foundation

// MARK: - Bots

struct Bot: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var role: String
    var symbol: String
    var cli: CLIKind
    var deviceID: Device.ID
    var folder: String
    var approval: ApprovalMode = .ask
    var isPaused = false
}

enum CLIKind: String, CaseIterable, Identifiable {
    case claudeCode, codex, gemini

    var id: Self { self }

    /// Product names are never translated.
    var name: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .codex: "Codex CLI"
        case .gemini: "Gemini CLI"
        }
    }
}

enum ApprovalMode: String, CaseIterable, Identifiable {
    case ask, automatic

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .ask: "Ask me first"
        case .automatic: "Run automatically"
        }
    }
}

enum BotStatus {
    case idle, running, waiting, paused, offline

    var title: LocalizedStringResource {
        switch self {
        case .idle: "Ready"
        case .running: "Working"
        case .waiting: "Needs approval"
        case .paused: "Paused"
        case .offline: "Offline"
        }
    }
}

// MARK: - Devices

struct Device: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var symbol: String
    var system: String
    var isOnline: Bool
    var clis: [CLIKind]
}

// MARK: - Tasks

struct Job: Identifiable, Hashable {
    var id = UUID()
    var botID: Bot.ID
    var title: String
    var date: Date
    var state: JobState
}

enum JobState {
    case running, waiting, done, stopped

    var title: LocalizedStringResource {
        switch self {
        case .running: "Working"
        case .waiting: "Needs approval"
        case .done: "Done"
        case .stopped: "Stopped"
        }
    }
}

struct Routine: Identifiable, Hashable {
    var id = UUID()
    var botID: Bot.ID
    var title: String
    var time: Date
    var repeats: Repeat
    var isOn = true

    enum Repeat: String, CaseIterable, Identifiable {
        case daily, weekdays, weekly

        var id: Self { self }

        var title: LocalizedStringResource {
            switch self {
            case .daily: "Every day"
            case .weekdays: "Weekdays"
            case .weekly: "Every week"
            }
        }
    }
}

// MARK: - Conversation

struct Message: Identifiable, Hashable {
    enum Content: Hashable {
        case user(String)
        case bot(String)
        case step(Step)
        case approval(Approval)
        case changes(ChangeSet)
    }

    var id = UUID()
    var date = Date.now
    var content: Content
}

struct Step: Hashable {
    enum State { case running, done, stopped }

    var title: String
    var state: State = .running
}

struct Approval: Hashable {
    enum State { case pending, allowed, denied }

    var title: String
    var command: String
    var state: State = .pending
}

struct ChangeSet: Hashable {
    enum State { case open, accepted, discarded }

    var title: String
    var branch: String
    var files: [FileChange]
    var state: State = .open

    var additions: Int { files.reduce(0) { $0 + $1.additions } }
    var deletions: Int { files.reduce(0) { $0 + $1.deletions } }
}

struct FileChange: Hashable, Identifiable {
    var path: String
    var lines: [DiffLine]

    var id: String { path }
    var additions: Int { lines.count { $0.kind == .added } }
    var deletions: Int { lines.count { $0.kind == .removed } }
}

struct DiffLine: Hashable, Identifiable {
    enum Kind { case context, added, removed }

    var id = UUID()
    var kind: Kind
    var text: String
}
