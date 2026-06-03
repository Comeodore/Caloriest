import CaloriestShared
import Foundation
import OSLog

final nonisolated class UITestDiaryRepository: DiaryRepositoryProtocol {

    private static let logger: Logger = .caloriest(.repositoryDiary)

    func addEntry(_ entry: DiaryEntry, uid: String) async throws {
        let entryId = entry.id ?? "uitest-entry-\(UUID().uuidString)"
        var copy = entry
        copy.id = entryId
        Self.logger
            .info(
                "[Diary] UITestDiaryRepository.addEntry day=\(copy.day, privacy: .public) meal=\(copy.meal.rawValue, privacy: .public)"
            )
        await MainActor.run {
            UITestDiaryStore.shared.append(copy)
        }
    }

    func deleteEntry(id: String, uid: String) async throws {
        Self.logger.info("[Diary] UITestDiaryRepository.deleteEntry id=\(id, privacy: .private)")
    }
}
