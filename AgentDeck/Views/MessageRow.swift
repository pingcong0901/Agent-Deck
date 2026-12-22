import LocalAuthentication
import SwiftUI

struct MessageRow: View {
    let message: Message
    let botID: Bot.ID
    let onReview: () -> Void

    var body: some View {
        switch message.content {
        case .user(let text):
            Text(text)
                .foregroundStyle(Color.canvas)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Color.primary, in: .rect(cornerRadius: 22))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
        case .bot(let text):
            Text(text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .step(let step):
            StepRow(step: step)
        case .approval(let approval):
            ApprovalCard(approval: approval, messageID: message.id, botID: botID)
        case .changes(let changes):
            ChangesCard(changes: changes, onReview: onReview)
        }
    }
}

private struct StepRow: View {
    let step: Step

    var body: some View {
        HStack(spacing: 10) {
            Group {
                switch step.state {
                case .running: ProgressView().controlSize(.small)
                case .done: Image(systemName: "checkmark.circle.fill")
                case .stopped: Image(systemName: "xmark.circle")
                }
            }
            .frame(width: 20)
            Text(step.title)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

private struct ApprovalCard: View {
    @Environment(AppStore.self) private var store
    @AppStorage("requireFaceID") private var requireFaceID = false
    let approval: Approval
    let messageID: Message.ID
    let botID: Bot.ID

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(approval.title, systemImage: "checkmark.shield").font(.headline)
            Text(approval.command)
                .font(.subheadline.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            switch approval.state {
            case .pending:
                HStack(spacing: 10) {
                    Button { store.decide(messageID, allow: false, for: botID) } label: {
                        Text("Deny").frame(maxWidth: .infinity)
                    }
                    .secondaryCapsule()
                    .accessibilityIdentifier("deny")
                    Button(action: allow) {
                        Text("Allow").fontWeight(.semibold).frame(maxWidth: .infinity)
                    }
                    .primaryCapsule()
                    .accessibilityIdentifier("allow")
                }
                .controlSize(.large)
            case .allowed:
                Label("Allowed", systemImage: "checkmark").font(.subheadline).foregroundStyle(.secondary)
            case .denied:
                Label("Denied", systemImage: "xmark").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color.card, in: .rect(cornerRadius: 26))
    }

    private func allow() {
        Task {
            if requireFaceID {
                guard await DeviceOwner.confirm() else { return }
            }
            store.decide(messageID, allow: true, for: botID)
        }
    }
}

private struct ChangesCard: View {
    let changes: ChangeSet
    let onReview: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(changes.title).font(.headline)
                HStack(spacing: 8) {
                    Text("\(changes.files.count) files")
                    DiffCount(additions: changes.additions, deletions: changes.deletions)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            switch changes.state {
            case .open:
                Button(action: onReview) {
                    Text("Review Changes").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .primaryCapsule()
                .accessibilityIdentifier("review")
            case .accepted:
                Label("Pull request created", systemImage: "checkmark").font(.subheadline).foregroundStyle(.secondary)
            case .discarded:
                Label("Discarded", systemImage: "xmark").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color.card, in: .rect(cornerRadius: 26))
    }
}

struct DiffCount: View {
    let additions: Int
    let deletions: Int

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: "+\(additions)").foregroundStyle(.green)
            Text(verbatim: "−\(deletions)").foregroundStyle(.red)
        }
        .monospacedDigit()
    }
}

/// Face ID, Touch ID or the device passcode.
enum DeviceOwner {
    static func confirm() async -> Bool {
        let reason = String(localized: "Confirm it’s you to approve this action.")
        return (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
