import SwiftUI

extension Color {
    /// Pure white in light mode, pure black in dark mode.
    /// `systemBackground` would turn grey inside sheets.
    static let canvas = Color(uiColor: UIColor { @Sendable in $0.userInterfaceStyle == .dark ? .black : .white })
    static let card = Color(uiColor: .secondarySystemBackground)
}

struct BotAvatar: View {
    let symbol: String
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: size, height: size)
            .background(Color.card, in: .circle)
            .accessibilityHidden(true)
    }
}

/// A bot's avatar that breathes while the bot works.
struct LiveAvatar: View {
    let bot: Bot
    let status: BotStatus
    var size: CGFloat = 48

    var body: some View {
        BotAvatar(symbol: bot.symbol, size: size)
            .symbolEffect(.breathe, isActive: status == .running)
            .overlay(alignment: .topTrailing) {
                if bot.isLead {
                    Image(systemName: "crown.fill")
                        .font(.system(size: size * 0.2))
                        .foregroundStyle(Color.canvas)
                        .padding(size * 0.08)
                        .background(Color.primary, in: .circle)
                        .accessibilityLabel("Lead")
                }
            }
    }
}

struct StatusLabel: View {
    let title: LocalizedStringResource
    let color: Color

    init(_ status: BotStatus) {
        title = status.title
        color = switch status {
        case .running: .green
        case .waiting: .orange
        case .idle, .paused, .offline: .secondary
        }
    }

    init(_ state: JobState) {
        title = state.title
        color = switch state {
        case .running: .green
        case .waiting: .orange
        case .done, .stopped: .secondary
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

/// The main action on a screen: black on white, or white on black.
struct PrimaryCapsule: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(.primary)
            .foregroundStyle(isEnabled ? AnyShapeStyle(Color.canvas) : AnyShapeStyle(.secondary))
    }
}

extension View {
    func primaryCapsule() -> some View { modifier(PrimaryCapsule()) }

    func secondaryCapsule() -> some View {
        buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary)
    }

    /// A full page below a tab: centered title, and no tab bar on iPhone.
    func focusedPage() -> some View { modifier(FocusedPage()) }

    /// Tells the user when something could not be saved, read or added.
    func problemAlert(_ store: AppStore) -> some View {
        alert(
            Text(store.problem?.title ?? "OK"),
            isPresented: .init(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } }),
            presenting: store.problem
        ) { _ in
            Button("OK") {}
        } message: {
            Text($0.message)
        }
    }

    /// A tab's first page: centered title, below the tab bar on iPad.
    func mainPage(_ title: LocalizedStringKey) -> some View { modifier(MainPage(title: title)) }

    /// Keeps text at a comfortable width on iPad.
    func readableWidth() -> some View {
        frame(maxWidth: 720).frame(maxWidth: .infinity)
    }

    /// Asks before unsaved changes are thrown away.
    func confirmDiscard(isPresented: Binding<Bool>, discard: @escaping () -> Void) -> some View {
        confirmationDialog("Discard your changes?", isPresented: isPresented, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive, action: discard)
        }
    }

    /// Native grouped list on a pure white or black background.
    func canvasList() -> some View {
        scrollContentBackground(.hidden).background(Color.canvas)
    }
}

extension EnvironmentValues {
    /// False while a page is still alive but behind the list, as in a collapsed split view.
    @Entry var isPageInFront = true
}

private struct FocusedPage: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isPageInFront) private var isInFront

    func body(content: Content) -> some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            // The iPad tab bar sits at the top and has to stay reachable.
            .toolbarVisibility(sizeClass == .compact && isInFront ? .hidden : .automatic, for: .tabBar)
    }
}

private struct MainPage: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let title: LocalizedStringKey

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                // The iPad tab bar covers the navigation title.
                if sizeClass == .regular {
                    Text(title)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// A text field that keeps its name visible while it is filled in.
struct LabeledField<Field: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            field.accessibilityLabel(title)
        }
    }
}
