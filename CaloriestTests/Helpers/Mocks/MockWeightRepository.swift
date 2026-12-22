import Foundation
@testable import Caloriest

final nonisolated class MockWeightRepository: WeightRepositoryProtocol {

    var upsertError: Error?
    private(set) var upsertCallCount = 0
    private(set) var upsertLastUid: String?
    private(set) var upsertLastDay: CalendarDay?
    private(set) var upsertLastKg: Double?

    func hasWeight(uid: String, day: CalendarDay) async -> Bool {
        upsertLastDay == day
    }

    func upsert(uid: String, day: CalendarDay, kg: Double) async throws {
        upsertCallCount += 1
        upsertLastUid = uid
        upsertLastDay = day
        upsertLastKg = kg
        if let upsertError {
            throw upsertError
        }
    }
}
