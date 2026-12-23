import Foundation

// MARK: - Bots

struct Bot: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var role: String
    var symbol: String
    var cli: CLIKind
    /// Empty means the tool's own default.
    var model = ""
    var projectID: Project.ID
    var approval: ApprovalMode = .ask
    var isPaused = false
    /// A lead splits work up and hands it to the other bots.
    var isLead = false
    var files: [BotFile] = BotFile.starterFiles
    var toolIDs: Set<ToolLink.ID> = []
}

enum CLIKind: String, CaseIterable, Identifiable, Codable {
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

    /// Short names the tool itself understands. Anything else can be typed in.
    var models: [String] {
        switch self {
        case .claudeCode: ["opus", "sonnet", "haiku"]
        case .codex, .gemini: []
        }
    }
}

enum ApprovalMode: String, CaseIterable, Identifiable, Codable {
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

// MARK: - Instruction files

/// A Markdown file the bot reads before it works.
struct BotFile: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var text: String

    static let agent = "AGENT.md"
    static let soul = "SOUL.md"
    static let memory = "MEMORY.md"
    static let tools = "TOOLS.md"
    static let user = "USER.md"
    static let standardNames = [agent, soul, memory, tools]

    var isStandard: Bool { Self.standardNames.contains(name) || name == Self.user }

    static var starterFiles: [BotFile] {
        standardNames.map { BotFile(name: $0, text: template(for: $0)) }
    }

    static func template(for name: String) -> String {
        switch name {
        case agent: String(localized: "template.agent")
        case soul: String(localized: "template.soul")
        case memory: String(localized: "template.memory")
        case tools: String(localized: "template.tools")
        case user: String(localized: "template.user")
        default: ""
        }
    }

    static func purpose(of name: String) -> LocalizedStringResource {
        switch name {
        case agent: "What it does and the rules it follows"
        case soul: "Personality and tone"
        case memory: "What it should remember"
        case tools: "How to use its tools"
        case user: "About you, shared with every bot"
        default: "Your own file"
        }
    }

    /// Turns what was typed into a safe Markdown file name.
    static func cleanName(_ typed: String) -> String {
        var name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        name = name.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
        guard !name.isEmpty else { return "" }
        return name.lowercased().hasSuffix(".md") ? name : name + ".md"
    }
}

// MARK: - Devices, projects and tools

struct Device: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var symbol: String
    var system: String
    var isOnline: Bool
    var clis: [CLIKind]
}

struct Project: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var deviceID: Device.ID
    var folder: String
    /// "owner/name", or empty.
    var repository = ""
    var branch = "main"
    var files: [FileNode] = []
    var previewHTML = ""

    func node(at path: [String]) -> FileNode? {
        var nodes = files
        var found: FileNode?
        for name in path {
            found = nodes.first { $0.name == name }
            nodes = found?.children ?? []
        }
        return found
    }
}

struct FileNode: Hashable, Codable, Identifiable {
    var name: String
    var text = ""
    /// Nil for a file.
    var children: [FileNode]?

    var id: String { name }
}

struct PullRequest: Identifiable, Hashable, Codable {
    enum State: String, Codable {
        case open, merged, closed

        var title: LocalizedStringResource {
            switch self {
            case .open: "Open"
            case .merged: "Merged"
            case .closed: "Closed"
            }
        }
    }

    var id = UUID()
    var projectID: Project.ID
    var botID: Bot.ID
    var number: Int
    var changes: ChangeSet
    var date = Date.now
    var state: State = .open
}

/// A service or MCP server that bots may use.
struct ToolLink: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var symbol: String
    var isConnected = false
    /// Set for servers the user added.
    var address = ""

    var isCustom: Bool { !address.isEmpty }
}

// MARK: - Tasks

struct Job: Identifiable, Hashable, Codable {
    var id = UUID()
    var botID: Bot.ID
    var title: String
    var date: Date
    var state: JobState
}

enum JobState: String, Codable {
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

struct Routine: Identifiable, Hashable, Codable {
    var id = UUID()
    var botID: Bot.ID
    var title: String
    var time: Date
    var repeats: Repeat
    var isOn = true
    /// Newest first.
    var runs: [Date] = []

    enum Repeat: String, CaseIterable, Identifiable, Codable {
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

/// An earlier conversation that was put away.
struct SavedConversation: Identifiable, Hashable, Codable {
    var id = UUID()
    var botID: Bot.ID
    var title: String
    var date: Date
    var messages: [Message]
}

struct Attachment: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var isImage: Bool
    /// File name inside the app's attachment folder.
    var storedName: String
}

struct Message: Identifiable, Hashable, Codable {
    enum Content: Hashable, Codable {
        case user(String, [Attachment])
        /// Work that a lead bot handed over.
        case assigned(by: Bot.ID, String)
        case bot(String)
        case step(Step)
        case delegation(to: Bot.ID, String)
        case approval(Approval)
        case changes(ChangeSet)
    }

    var id = UUID()
    var date = Date.now
    var content: Content
}

struct Step: Hashable, Codable {
    enum State: String, Codable { case running, done, stopped }

    var title: String
    /// What the tool printed. Shown when the step is opened.
    var detail = ""
    var state: State = .running
}

struct Approval: Hashable, Codable {
    enum State: String, Codable { case pending, allowed, denied }

    var title: String
    var command: String
    var state: State = .pending
}

struct ChangeSet: Hashable, Codable {
    enum State: String, Codable { case open, accepted, discarded }

    var title: String
    var branch: String
    var files: [FileChange]
    var state: State = .open

    var additions: Int { files.reduce(0) { $0 + $1.additions } }
    var deletions: Int { files.reduce(0) { $0 + $1.deletions } }
}

struct FileChange: Hashable, Identifiable, Codable {
    var path: String
    var lines: [DiffLine]

    var id: String { path }
    var additions: Int { lines.count { $0.kind == .added } }
    var deletions: Int { lines.count { $0.kind == .removed } }
}

struct DiffLine: Hashable, Identifiable, Codable {
    enum Kind: String, Codable { case context, added, removed }

    var id = UUID()
    var kind: Kind
    var text: String
}
