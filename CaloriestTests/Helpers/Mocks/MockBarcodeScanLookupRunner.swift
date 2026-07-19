import Foundation
@testable import Caloriest

final nonisolated class MockBarcodeScanLookupRunner: BarcodeScanLookupRunner {

    var runLookupHandler: ((String) async -> Void)?
    private(set) var runLookupCallCount = 0
    private(set) var recordedBarcodes: [String] = []

    func runLookup(barcode: String) async {
        runLookupCallCount += 1
        recordedBarcodes.append(barcode)
        if let runLookupHandler {
            await runLookupHandler(barcode)
        }
    }
}
