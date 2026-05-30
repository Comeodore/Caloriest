import Foundation
@testable import Caloriest

final nonisolated class MockFoodRepository: FoodRepositoryProtocol {

    var findByBarcodeHandler: ((String, String) async throws -> Food?)?
    private(set) var findByBarcodeCallCount = 0
    private(set) var findByBarcodeLastArgs: (barcode: String, uid: String)?

    var materializeAndLogError: Error?
    private(set) var materializeAndLogCallCount = 0
    private(set) var materializeAndLogLastFood: Food?
    private(set) var materializeAndLogLastDiaryEntry: DiaryEntry?
    private(set) var materializeAndLogLastUid: String?

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        findByBarcodeCallCount += 1
        findByBarcodeLastArgs = (barcode, uid)
        if let handler = findByBarcodeHandler {
            return try await handler(barcode, uid)
        }
        return nil
    }

    @discardableResult
    func materializeAndLog(
        food: Food,
        diaryEntry: DiaryEntry,
        uid: String
    ) async throws -> (foodId: String, entryId: String) {
        materializeAndLogCallCount += 1
        materializeAndLogLastFood = food
        materializeAndLogLastDiaryEntry = diaryEntry
        materializeAndLogLastUid = uid
        if let materializeAndLogError {
            throw materializeAndLogError
        }
        return (foodId: "mock-food-id", entryId: "mock-entry-id")
    }
}
