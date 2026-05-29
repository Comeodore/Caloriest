import Foundation
@testable import Caloriest

final nonisolated class MockFoodRepository: FoodRepositoryProtocol {

    var findByBarcodeHandler: ((String, String) async throws -> Food?)?
    private(set) var findByBarcodeCallCount = 0
    private(set) var findByBarcodeLastArgs: (barcode: String, uid: String)?

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        findByBarcodeCallCount += 1
        findByBarcodeLastArgs = (barcode, uid)
        if let handler = findByBarcodeHandler {
            return try await handler(barcode, uid)
        }
        return nil
    }
}
