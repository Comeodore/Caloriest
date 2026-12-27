import Foundation
import OSLog

nonisolated struct RecipeDraftStore {

    private static let logger: Logger = .caloriest(.recipe)

    let uid: String

    private let folder: URL

    private var draftFile: URL {
        folder.appending(path: "draft.json")
    }

    private var photoFile: URL {
        folder.appending(path: "photo.jpg")
    }

    init(uid: String, root: URL = .applicationSupportDirectory) {
        self.uid = uid
        folder = root.appending(path: "RecipeDraft").appending(path: uid)
    }

    func load() -> RecipeDraftSnapshot? {
        guard let data = try? Data(contentsOf: draftFile) else { return nil }
        do {
            return try JSONDecoder().decode(RecipeDraftSnapshot.self, from: data)
        } catch {
            Self.logger.error("[Recipe] draftStore.load unreadable draft: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func loadPhoto() -> Data? {
        try? Data(contentsOf: photoFile)
    }

    func save(_ snapshot: RecipeDraftSnapshot?) {
        guard let snapshot else {
            clear()
            return
        }
        write(to: draftFile) { try JSONEncoder().encode(snapshot) }
    }

    func savePhoto(_ photo: Data?) {
        guard let photo else {
            try? FileManager.default.removeItem(at: photoFile)
            return
        }
        write(to: photoFile) { photo }
    }

    func clear() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(to file: URL, _ content: () throws -> Data) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try content().write(to: file, options: .atomic)
        } catch {
            Self.logger.error("[Recipe] draftStore.write failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
