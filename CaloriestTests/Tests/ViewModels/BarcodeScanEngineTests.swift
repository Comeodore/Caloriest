import XCTest
@testable import Caloriest

@MainActor
final class BarcodeScanEngineTests: BaseTestCase {

    private func makeEngine() -> BarcodeScanEngine<String> {
        let engine = BarcodeScanEngine<String>(camera: MockScannerCamera())
        engine.stage = .scanning
        return engine
    }

    func test_handleBarcode_canonicalizesToGtin14_beforeInvokingRunLookup() async {
        let engine = makeEngine()
        let delegate = MockBarcodeScanLookupRunner()
        engine.delegate = delegate

        engine.handleBarcode("5449000030856")
        await engine.lookupTask?.value

        XCTAssertEqual(
            delegate.recordedBarcodes,
            ["05449000030856"],
            "Spec: handleBarcode canonicalizes via BarcodeFormat.gtin14 BEFORE invoking the delegate — the " +
                "13-digit scanned code '5449000030856' must reach runLookup(barcode:) as the 14-digit canonical " +
                "'05449000030856', never the raw scan. " +
                "Mutant: passing the raw barcode straight to the delegate (skipping canonicalization) would record " +
                "the un-padded 13-digit string instead."
        )
    }

    func test_handleBarcode_looking_stageCarriesCanonicalBarcode_notRawInput() async {
        let engine = makeEngine()
        let delegate = MockBarcodeScanLookupRunner()
        engine.delegate = delegate

        engine.handleBarcode("5449000030856")

        if case let .looking(barcode) = engine.stage {
            XCTAssertEqual(
                barcode,
                "05449000030856",
                "Spec: beginLookup transitions to .looking(barcode:) using the SAME canonical code passed to " +
                    "runLookup — the UI-facing stage must never leak the pre-canonicalization raw scan. " +
                    "Mutant: canonicalizing only for the lastHandled comparison (or only for the delegate call) " +
                    "while leaving .looking with the raw '5449000030856' would fail this assertion."
            )
        } else {
            XCTFail("Expected .looking stage immediately after handleBarcode, got \(engine.stage)")
        }

        await engine.lookupTask?.value
    }

    func test_handleBarcode_rawThenAlreadyCanonicalForm_dedupesToOneLookup() async {
        let engine = makeEngine()
        let delegate = MockBarcodeScanLookupRunner()
        engine.delegate = delegate

        engine.handleBarcode("5449000030856")
        await engine.lookupTask?.value

        engine.handleBarcode("05449000030856")
        await engine.lookupTask?.value

        XCTAssertEqual(
            delegate.runLookupCallCount,
            1,
            "Spec: 'scanning \"5449000030856\" then \"05449000030856\" is ONE lookup (dedupe on canonical form)' — " +
                "the lastHandled comparison must run AFTER canonicalization, so the two textually-different raw " +
                "scans of the same physical barcode collide. " +
                "Mutant: comparing lastHandled against the RAW (pre-canonicalization) barcode would treat these as " +
                "two distinct codes and fire a second lookup."
        )
        XCTAssertEqual(
            delegate.recordedBarcodes,
            ["05449000030856"],
            "Only the first (deduped) call should ever reach the delegate, carrying the canonical form."
        )
    }

    func test_handleBarcode_distinctCanonicalForms_bothLookUp() async {
        let engine = makeEngine()
        let delegate = MockBarcodeScanLookupRunner()
        engine.delegate = delegate

        engine.handleBarcode("12345678")
        await engine.lookupTask?.value
        engine.transition(to: .scanning)

        engine.handleBarcode("5449000030856")
        await engine.lookupTask?.value

        XCTAssertEqual(
            delegate.runLookupCallCount,
            2,
            "Sanity/boundary: two scans whose canonical GTIN-14 forms genuinely differ must NOT be deduped — the " +
                "canonicalize-before-dedupe change must not over-collapse distinct barcodes. " +
                "Mutant: a dedupe check ignoring the barcode value entirely (e.g. gating on 'any prior scan') would " +
                "wrongly collapse this to a single call."
        )
        XCTAssertEqual(
            delegate.recordedBarcodes,
            ["00000012345678", "05449000030856"],
            "Each distinct canonical form must be recorded in scan order."
        )
    }
}
