import CaloriestStore
import Foundation

protocol WeightRepositoryProtocol {
    func upsert(uid: String, day: CalendarDay, kg: Double) async throws
    func hasWeight(uid: String, day: CalendarDay) async -> Bool
}

struct WeightRepository: WeightRepositoryProtocol {
    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    func hasWeight(uid: String, day: CalendarDay) async -> Bool {
        await (try? data.store.read(.weight(on: day.row))) != nil
    }

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws {
        try await data.write(.weight) { try await $0.saveWeight(kg, on: day.row) }
    }
}
