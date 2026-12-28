import CaloriestStore
import Foundation

protocol MeasurementsRepositoryProtocol {
    func save(uid: String, record: BodyMeasurements) async throws
    func delete(uid: String, record: BodyMeasurements) async throws
}

nonisolated enum MeasurementsError: Error {
    case outOfRange
}

struct MeasurementsRepository: MeasurementsRepositoryProtocol {
    let data: LocalData

    nonisolated init(data: LocalData = .shared) {
        self.data = data
    }

    func save(uid: String, record: BodyMeasurements) async throws {
        guard record.isWithinLimits else { throw MeasurementsError.outOfRange }
        let row = record.row
        try await data.write(.measurements) { try await $0.saveMeasurements(row) }
    }

    func delete(uid: String, record: BodyMeasurements) async throws {
        let row = record.row
        try await data.write(.measurements) { try await $0.deleteMeasurements(row) }
    }
}
