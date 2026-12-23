import ActivityKit
import SwiftUI
import WidgetKit

@main
struct AgentDeckLiveBundle: WidgetBundle {
    var body: some Widget {
        RunLiveActivity()
    }
}

/// A bot's progress on the Lock Screen and in the Dynamic Island.
struct RunLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunAttributes.self) { context in
            LockScreenView(run: context.attributes, state: context.state)
                .padding(18)
                .widgetURL(context.attributes.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.attributes.symbol).font(.title2).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StatusDot(isWaiting: context.state.isWaiting).padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.botName).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 2) {
                        Text(context.attributes.task).font(.subheadline).lineLimit(1)
                        Text(context.state.status).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol)
            } compactTrailing: {
                StatusDot(isWaiting: context.state.isWaiting)
            } minimal: {
                Image(systemName: context.attributes.symbol)
            }
            .widgetURL(context.attributes.url)
        }
    }
}

private struct LockScreenView: View {
    let run: RunAttributes
    let state: RunAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: run.symbol)
                .font(.title3)
                .frame(width: 48, height: 48)
                .background(.quaternary, in: .circle)
            VStack(alignment: .leading, spacing: 3) {
                Text(run.botName).font(.headline)
                Text(run.task).font(.subheadline).lineLimit(1)
                Text(state.status).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            StatusDot(isWaiting: state.isWaiting)
        }
    }
}

private struct StatusDot: View {
    let isWaiting: Bool

    var body: some View {
        Image(systemName: isWaiting ? "exclamationmark.circle.fill" : "circle.dotted")
            .foregroundStyle(isWaiting ? .orange : .green)
    }
}
