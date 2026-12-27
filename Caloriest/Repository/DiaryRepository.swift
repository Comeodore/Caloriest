import CaloriestStore
import Foundation

protocol DiaryRepositoryProtocol {
    func deleteEntry(id: String, uid: String) async throws
    func updateEntry(
        id: String,
        meal: Meal,
        grams: Double,
        cachedMacros: CachedMacros,
        newName: NewName?,
        uid: String
    ) async throws
}

nonisolated struct NewName: Equatable {

    var name: String
    var brand: String?
}

struct DiaryRepository: DiaryRepositoryProtocol {
    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    nonisolated func observeEntries(day: CalendarDay) -> AsyncStream<[DiaryEntry]> {
        data.stream(.day(day))
    }

    func entries(on day: CalendarDay) async -> [DiaryEntry] {
        await data.value(.day(day))
    }

    nonisolated func observeLoggedDays(from first: CalendarDay, through last: CalendarDay) -> AsyncStream<Set<CalendarDay>> {
        data.stream(.loggedDays(from: first, through: last))
    }

    func updateEntry(
        id: String,
        meal: Meal,
        grams: Double,
        cachedMacros: CachedMacros,
        newName: NewName?,
        uid: String
    ) async throws {
        guard let id = RowID.uuid(id) else { return }
        try await data.write(.diary) { store in
            try await store.editEntry(
                id,
                meal: meal.row,
                grams: grams,
                nutrition: cachedMacros.nutrition,
                newName: newName.map { ItemName(name: $0.name, brand: $0.brand) }
            )
        }
    }

    func deleteEntry(id: String, uid: String) async throws {
        guard let id = RowID.uuid(id) else { return }
        try await data.write(.diary) { try await $0.deleteEntry(id) }
    }
}
