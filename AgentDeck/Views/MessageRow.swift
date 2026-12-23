import LocalAuthentication
import SwiftUI

struct MessageRow: View {
    let message: Message
    let botID: Bot.ID
    let onReview: () -> Void
    let onEdit: (String) -> Void

    var body: some View {
        switch message.content {
        case .user(let text, let attachments):
            VStack(alignment: .trailing, spacing: 8) {
                ForEach(attachments) { AttachmentChip(attachment: $0) }
                bubble(text)
                    .contextMenu {
                        copyButton(text)
                        Button("Edit and Send Again", systemImage: "pencil") { onEdit(text) }
                    }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 48)
        case .assigned(let lead, let text):
            VStack(alignment: .trailing, spacing: 6) {
                AssignedLabel(leadID: lead)
                bubble(text).contextMenu { copyButton(text) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 48)
        case .bot(let text):
            MarkdownText(text)
                .textSelection(.enabled)
        case .step(let step):
            StepRow(step: step)
        case .delegation(let member, let task):
            DelegationCard(botID: member, task: task)
        case .approval(let approval):
            ApprovalCard(approval: approval, messageID: message.id, botID: botID)
        case .changes(let changes):
            ChangesCard(changes: changes, onReview: onReview)
        }
    }

    private func bubble(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(Color.canvas)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(Color.primary, in: .rect(cornerRadius: 22))
    }

    private func copyButton(_ text: String) -> some View {
        Button("Copy", systemImage: "square.on.square") { UIPasteboard.general.string = text }
    }
}

private struct AssignedLabel: View {
    @Environment(AppStore.self) private var store
    let leadID: Bot.ID

    var body: some View {
        if let name = store.bot(leadID)?.name {
            Label("From \(name)", systemImage: "crown").font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct StepRow: View {
    let step: Step
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.smooth) { isOpen.toggle() } } label: { title }
                .buttonStyle(.plain)
                .disabled(step.detail.isEmpty)
            if isOpen { CodeBlock(code: step.detail) }
        }
    }

    private var title: some View {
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
            if !step.detail.isEmpty {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .contentShape(.rect)
    }
}

/// Work a lead handed over. Opens the other bot's conversation.
private struct DelegationCard: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    let botID: Bot.ID
    let task: String

    var body: some View {
        if let bot = store.bot(botID) {
            let status = store.status(of: bot)
            Button { router.open(bot: botID) } label: {
                HStack(spacing: 14) {
                    LiveAvatar(bot: bot, status: status, size: 42)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(bot.name).font(.headline)
                        Text(task).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        StatusLabel(status)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .multilineTextAlignment(.leading)
                .padding(16)
                .background(Color.card, in: .rect(cornerRadius: 26))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("delegation-\(bot.name)")
        }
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
