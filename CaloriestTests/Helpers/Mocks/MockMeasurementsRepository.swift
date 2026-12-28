import Foundation
@testable import Caloriest

final nonisolated class MockMeasurementsRepository: MeasurementsRepositoryProtocol {

    var saveError: Error?
    private(set) var saved: [BodyMeasurements] = []
    private(set) var deleted: [BodyMeasurements] = []

    func save(uid: String, record: BodyMeasurements) async throws {
        if let saveError { throw saveError }
        saved.append(record)
    }

    func delete(uid: String, record: BodyMeasurements) async throws {
        deleted.append(record)
    }
}
