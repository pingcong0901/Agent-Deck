import Foundation

/// Sample content shown until the backend exists.
enum DemoData {
    static let mac = Device(name: "MacBook Pro", symbol: "laptopcomputer", system: "macOS", isOnline: true, clis: [.claudeCode, .codex])
    static let cloud = Device(name: "Cloud Server", symbol: "server.rack", system: "Ubuntu", isOnline: true, clis: [.claudeCode, .gemini])
    static let mini = Device(name: "Mac mini", symbol: "macmini", system: "macOS", isOnline: false, clis: [.codex])
    static let devices = [mac, cloud, mini]

    static let github = ToolLink(name: "GitHub", symbol: "arrow.triangle.branch", isConnected: true)
    static let tools = [
        github,
        ToolLink(name: "Gmail", symbol: "envelope"),
        ToolLink(name: "Google Calendar", symbol: "calendar"),
        ToolLink(name: "Slack", symbol: "number"),
        ToolLink(name: "Notion", symbol: "doc.text"),
    ]

    static let shop = Project(
        name: "Shop", deviceID: mac.id, folder: "~/Projects/shop-web", repository: "acme/shop-web",
        files: [
            FileNode(name: "src", children: [
                FileNode(name: "auth", children: [
                    FileNode(name: "session.ts", text: "export function getSession(id: string) {\n  return store.get(id)\n}\n"),
                ]),
                FileNode(name: "index.html", text: previewHTML),
            ]),
            FileNode(name: "tests", children: [
                FileNode(name: "session.test.ts", text: "describe('session', () => {\n})\n"),
            ]),
            FileNode(name: "package.json", text: "{\n  \"name\": \"shop-web\",\n  \"scripts\": {\n    \"test\": \"vitest run\"\n  }\n}\n"),
            FileNode(name: "README.md", text: "# Shop\n\nThe online shop.\n\n- Run `npm install`\n- Run `npm test`\n"),
        ],
        previewHTML: previewHTML
    )
    static let research = Project(
        name: "Research", deviceID: cloud.id, folder: "~/research",
        files: [FileNode(name: "report.md", text: "# Payment providers\n\n- **Fees**\n- **Payout time**\n- **Supported countries**\n")]
    )
    static let api = Project(name: "API", deviceID: mini.id, folder: "~/Projects/api", repository: "acme/api")
    static let projects = [shop, research, api]

    static let lead = Bot(name: "Ada", role: String(localized: "Leads the team"), symbol: "person.2", cli: .claudeCode, model: "opus", projectID: shop.id, isLead: true, toolIDs: [github.id])
    static let builder = Bot(name: "Nova", role: String(localized: "Builds features"), symbol: "hammer", cli: .claudeCode, model: "sonnet", projectID: shop.id, toolIDs: [github.id])
    static let reviewer = Bot(name: "Atlas", role: String(localized: "Reviews code"), symbol: "checkmark.seal", cli: .codex, projectID: shop.id, toolIDs: [github.id])
    static let researcher = Bot(name: "Iris", role: String(localized: "Research and reports"), symbol: "text.magnifyingglass", cli: .gemini, projectID: research.id, approval: .automatic)
    static let keeper = Bot(name: "Milo", role: String(localized: "Keeps dependencies up to date"), symbol: "shippingbox", cli: .codex, projectID: api.id)
    static let bots = [lead, builder, reviewer, researcher, keeper]

    static var state: SavedState {
        SavedState(
            bots: bots, devices: devices, projects: projects, tools: tools, jobs: jobs, routines: routines,
            pullRequests: pullRequests, conversations: conversations, history: history,
            userFile: BotFile(name: BotFile.user, text: BotFile.template(for: BotFile.user))
        )
    }

    static var pullRequests: [PullRequest] {
        var changes = changeSet
        changes.title = String(localized: "Add a dark theme to checkout")
        changes.branch = "agent/checkout-dark-theme"
        changes.state = .accepted
        return [PullRequest(projectID: shop.id, botID: builder.id, number: 41, changes: changes, date: ago(2900), state: .merged)]
    }

    static var history: [SavedConversation] {
        [SavedConversation(botID: builder.id, title: String(localized: "Make the menu easier to use"), date: ago(4300), messages: [
            Message(date: ago(4300), content: .user(String(localized: "Make the menu easier to use"), [])),
            Message(date: ago(4290), content: .bot(String(localized: "Finished. All tests pass and the changes are ready for you to review."))),
        ])]
    }

    static let previewHTML = """
    <!doctype html>
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <style>
      :root { color-scheme: light dark; font: 17px -apple-system, sans-serif; }
      body { margin: 0; padding: 32px 24px; }
      h1 { font-size: 34px; margin: 0 0 24px; }
      .item { display: flex; justify-content: space-between; padding: 18px 0; border-bottom: 1px solid #8883; }
      button { width: 100%; margin-top: 32px; padding: 16px; border: 0; border-radius: 99px; font: 600 17px -apple-system; background: CanvasText; color: Canvas; }
    </style>
    <h1>Checkout</h1>
    <div class="item"><span>Linen shirt</span><span>1</span></div>
    <div class="item"><span>Canvas bag</span><span>2</span></div>
    <button>Place order</button>
    """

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
            Routine(botID: researcher.id, title: String(localized: "Morning news summary"), time: clock(8, 30), repeats: .weekdays, runs: [ago(1440), ago(2880)]),
            Routine(botID: keeper.id, title: String(localized: "Check for security updates"), time: clock(21, 0), repeats: .weekly, isOn: false),
        ]
    }

    static var conversations: [Bot.ID: [Message]] {
        [
            lead.id: [
                Message(date: ago(7), content: .user(String(localized: "Get checkout ready for launch"), [])),
                Message(date: ago(7), content: .bot(String(localized: "sample.lead"))),
                Message(date: ago(6), content: .delegation(to: builder.id, String(localized: "Add a dark theme to checkout"))),
                Message(date: ago(6), content: .delegation(to: researcher.id, String(localized: "Compare three payment providers"))),
            ],
            builder.id: [
                Message(date: ago(6), content: .assigned(by: lead.id, String(localized: "Add a dark theme to checkout"))),
                Message(date: ago(6), content: .bot(String(localized: "On it. I’ll follow the system appearance and keep the layout the same."))),
                Message(date: ago(5), content: .step(Step(title: String(localized: "Reading the project"), detail: "package.json\nREADME.md\nsrc/index.html", state: .done))),
                Message(date: ago(5), content: .step(Step(title: String(localized: "Editing 2 files"), detail: "src/checkout.css\nsrc/checkout.html", state: .done))),
                Message(date: ago(4), content: .approval(Approval(title: String(localized: "Run the tests"), command: "npm test -- checkout"))),
            ],
            reviewer.id: [
                Message(date: ago(41), content: .user(String(localized: "Review the sign-in changes"), [])),
                Message(date: ago(40), content: .step(Step(title: String(localized: "Reading the project"), detail: "package.json\nREADME.md\nsrc/index.html", state: .done))),
                Message(date: ago(38), content: .bot(String(localized: "I found one problem: expired sessions were not cleared. I fixed it below."))),
                Message(date: ago(38), content: .changes(changeSet)),
            ],
            researcher.id: [
                Message(date: ago(134), content: .user(String(localized: "Compare three payment providers"), [])),
                Message(date: ago(130), content: .bot(String(localized: "The comparison is ready. I saved it as report.md in your folder."))),
            ],
            keeper.id: [
                Message(date: ago(1501), content: .user(String(localized: "Update outdated packages"), [])),
                Message(date: ago(1500), content: .step(Step(title: String(localized: "Reading the project"), detail: "package.json\nREADME.md\nsrc/index.html", state: .stopped))),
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
