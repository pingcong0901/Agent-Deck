import Foundation
import UIKit

/// Everything the app remembers between launches.
struct SavedState: Codable {
    var bots: [Bot]
    var devices: [Device]
    var projects: [Project]
    var tools: [ToolLink]
    var jobs: [Job]
    var routines: [Routine]
    var pullRequests: [PullRequest]
    var conversations: [Bot.ID: [Message]]
    var history: [SavedConversation]
    var userFile: BotFile
}

/// Keeps the state and attachments in the app's private folder on this device.
enum Storage {
    private static let folder = URL.applicationSupportDirectory.appending(path: "AgentDeck", directoryHint: .isDirectory)
    private static let stateFile = folder.appending(path: "state.json")
    private static let attachments = folder.appending(path: "Attachments", directoryHint: .isDirectory)

    static func load() -> SavedState? {
        guard let data = try? Data(contentsOf: stateFile) else { return nil }
        return try? JSONDecoder().decode(SavedState.self, from: data)
    }

    static func save(_ state: SavedState) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: stateFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            assertionFailure("Could not save: \(error)")
        }
    }

    static func erase() {
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: Attachments

    static func url(of attachment: Attachment) -> URL {
        attachments.appending(path: attachment.storedName)
    }

    static func addImage(_ data: Data) -> Attachment? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, 1600 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        guard let small = image.preparingThumbnail(of: size)?.jpegData(compressionQuality: 0.8) else { return nil }
        return store(small, name: String(localized: "Photo"), suffix: "jpg", isImage: true)
    }

    /// `url` comes from the system file picker, so access has to be opened first.
    static func addFile(at url: URL) -> Attachment? {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return store(data, name: url.lastPathComponent, suffix: url.pathExtension, isImage: false)
    }

    private static func store(_ data: Data, name: String, suffix: String, isImage: Bool) -> Attachment? {
        let storedName = UUID().uuidString + (suffix.isEmpty ? "" : "." + suffix)
        let attachment = Attachment(name: name, isImage: isImage, storedName: storedName)
        do {
            try FileManager.default.createDirectory(at: attachments, withIntermediateDirectories: true)
            try data.write(to: url(of: attachment), options: .atomic)
            return attachment
        } catch {
            return nil
        }
    }
}
