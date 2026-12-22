import Foundation

/// Sample content shown until the backend exists.
enum DemoData {
    static let mac = Device(name: "MacBook Pro", symbol: "laptopcomputer", system: "macOS", isOnline: true, clis: [.claudeCode, .codex])
    static let cloud = Device(name: "Cloud Server", symbol: "server.rack", system: "Ubuntu", isOnline: true, clis: [.claudeCode, .gemini])
    static let mini = Device(name: "Mac mini", symbol: "macmini", system: "macOS", isOnline: false, clis: [.codex])
    static let devices = [mac, cloud, mini]

    static let builder = Bot(name: "Nova", role: String(localized: "Builds features"), symbol: "hammer", cli: .claudeCode, deviceID: mac.id, folder: "~/Projects/shop-web")
    static let reviewer = Bot(name: "Atlas", role: String(localized: "Reviews code"), symbol: "checkmark.seal", cli: .codex, deviceID: mac.id, folder: "~/Projects/shop-web")
    static let researcher = Bot(name: "Iris", role: String(localized: "Research and reports"), symbol: "text.magnifyingglass", cli: .gemini, deviceID: cloud.id, folder: "~/research", approval: .automatic)
    static let keeper = Bot(name: "Milo", role: String(localized: "Keeps dependencies up to date"), symbol: "shippingbox", cli: .codex, deviceID: mini.id, folder: "~/Projects/api")
    static let bots = [builder, reviewer, researcher, keeper]

    static var jobs: [Job] {
        [
            Job(botID: builder.id, title: String(localized: "Add a dark theme to checkout"), date: ago(4), state: .waiting),
            Job(botID: reviewer.id, title: String(localized: "Review the sign-in changes"), date: ago(38), state: .done),
            Job(botID: researcher.id, title: String(localized: "Compare three payment providers"), date: ago(130), state: .done),
            Job(botID: keeper.id, title: String(localized: "Update outdated packages"), date: ago(1500), state: .stopped),
        ]
    }

    static var routines: [Routine] {
        [
            Routine(botID: researcher.id, title: String(localized: "Morning news summary"), time: clock(8, 30), repeats: .weekdays),
            Routine(botID: keeper.id, title: String(localized: "Check for security updates"), time: clock(21, 0), repeats: .weekly, isOn: false),
        ]
    }

    static var conversations: [Bot.ID: [Message]] {
        [
            builder.id: [
                Message(date: ago(6), content: .user(String(localized: "Add a dark theme to checkout"))),
                Message(date: ago(6), content: .bot(String(localized: "On it. I’ll follow the system appearance and keep the layout the same."))),
                Message(date: ago(5), content: .step(Step(title: String(localized: "Reading the project"), state: .done))),
                Message(date: ago(5), content: .step(Step(title: String(localized: "Editing 2 files"), state: .done))),
                Message(date: ago(4), content: .approval(Approval(title: String(localized: "Run the tests"), command: "npm test -- checkout"))),
            ],
            reviewer.id: [
                Message(date: ago(41), content: .user(String(localized: "Review the sign-in changes"))),
                Message(date: ago(40), content: .step(Step(title: String(localized: "Reading the project"), state: .done))),
                Message(date: ago(38), content: .bot(String(localized: "I found one problem: expired sessions were not cleared. I fixed it below."))),
                Message(date: ago(38), content: .changes(changeSet)),
            ],
            researcher.id: [
                Message(date: ago(134), content: .user(String(localized: "Compare three payment providers"))),
                Message(date: ago(130), content: .bot(String(localized: "The comparison is ready. I saved it as report.md in your folder."))),
            ],
            keeper.id: [
                Message(date: ago(1501), content: .user(String(localized: "Update outdated packages"))),
                Message(date: ago(1500), content: .step(Step(title: String(localized: "Reading the project"), state: .stopped))),
            ],
        ]
    }

    static var changeSet: ChangeSet {
        ChangeSet(
            title: String(localized: "Clear expired sessions"),
            branch: "agent/clear-expired-sessions",
            files: [
                FileChange(path: "src/auth/session.ts", lines: [
                    DiffLine(kind: .context, text: "export function getSession(id: string) {"),
                    DiffLine(kind: .removed, text: "  return store.get(id)"),
                    DiffLine(kind: .added, text: "  const session = store.get(id)"),
                    DiffLine(kind: .added, text: "  if (session && session.expiresAt < Date.now()) {"),
                    DiffLine(kind: .added, text: "    store.delete(id)"),
                    DiffLine(kind: .added, text: "    return undefined"),
                    DiffLine(kind: .added, text: "  }"),
                    DiffLine(kind: .added, text: "  return session"),
                    DiffLine(kind: .context, text: "}"),
                ]),
                FileChange(path: "tests/session.test.ts", lines: [
                    DiffLine(kind: .context, text: "describe('session', () => {"),
                    DiffLine(kind: .added, text: "  it('drops expired sessions', () => {"),
                    DiffLine(kind: .added, text: "    expect(getSession('old')).toBeUndefined()"),
                    DiffLine(kind: .added, text: "  })"),
                    DiffLine(kind: .context, text: "})"),
                ]),
            ]
        )
    }

    private static func ago(_ minutes: Double) -> Date { .now.addingTimeInterval(-minutes * 60) }

    private static func clock(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }
}
