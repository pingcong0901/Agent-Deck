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

    /// Native grouped list on a pure white or black background.
    func canvasList() -> some View {
        scrollContentBackground(.hidden).background(Color.canvas)
    }
}
