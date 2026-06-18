import XCTest
@testable import Caloriest

@MainActor
final class ShareImportCoordinatorTests: BaseTestCase {

    private func validDish(name: String = "Test Dish") -> Dish {
        let ingredient = DishIngredient.makeMock(name: "Flour", grams: 100, per100g: CachedMacros(kcal: 364, p: 10, f: 1, c: 76))
        let portion = RecipeIngredientPortion(grams: 100, per100g: ingredient.per100g)
        let rawWeight = RecipeMath.rawWeight(of: [portion])
        let totals = RecipeMath.totals(of: [portion])
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        )
        return Dish.makeMock(
            id: nil,
            name: name,
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            cookedWeightG: nil,
            totals: totals,
            per100g: per100g
        )
    }

    func test_shareImportCoordinator_validCaloriestImportURL_returnsTrueAndStateIsPending_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let dish = validDish(name: "Borscht")
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [dish])

        let result = coordinator.handleIncoming(url: url)

        XCTAssertTrue(
            result,
            "Spec §7.8 ShareImportCoordinator: a caloriest://import?d=… URL produced by " +
                "RecipeShareLinkBuilder.customSchemeURL must be accepted. Returns true signals to " +
                "the onOpenURL handler that this agent consumed it (not fallthrough to another). " +
                "Mutant: guard fails on valid URL → returns false, import never fires."
        )
        if case let .pending(dishes) = coordinator.state {
            XCTAssertEqual(
                dishes.count,
                1,
                "Spec §7.8: .pending must carry the decoded array; one dish encoded → one dish in state. " +
                    "Mutant: decode result discarded → pending([]) — zero dishes, import shows empty sheet."
            )
            XCTAssertEqual(
                dishes[0].name,
                "Borscht",
                "Spec §7.8: dish name must survive the URL round-trip encode → handleIncoming(url:) → .pending. " +
                    "Mutant: codec base64url encoding broken → decode throws → state .failed instead of .pending."
            )
        } else {
            XCTFail("Expected state .pending after valid caloriest import URL; got \(coordinator.state)")
        }
    }

    func test_shareImportCoordinator_httpsURL_returnsFalseAndStateRemainsIdle_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let url = try XCTUnwrap(URL(string: "https://example.com/import?d=abc"))

        let result = coordinator.handleIncoming(url: url)

        XCTAssertFalse(
            result,
            "Spec §7.8 ShareImportCoordinator: an https URL must NOT be consumed — returning false lets " +
                "the onOpenURL chain pass it through to other handlers (e.g. universal links). " +
                "Mutant: scheme guard missing → https consumed, OAuth redirect swallowed."
        )
        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: state must stay .idle when the URL is rejected; .failed or .pending would be wrong. " +
                "Mutant: state set to .failed on any unrecognised URL → import error sheet shown for OAuth redirects."
        )
    }

    func test_shareImportCoordinator_googleSignInReversedClientIdURL_returnsFalseAndStateRemainsIdle_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let url = try XCTUnwrap(URL(string: "com.googleusercontent.apps.123456-abc:/oauth2callback"))

        let result = coordinator.handleIncoming(url: url)

        XCTAssertFalse(
            result,
            "Spec §7.8 + CLAUDE.md §5.2: the reversed-client-id scheme used by GoogleSignIn must NOT be " +
                "consumed by the import coordinator — this is the critical onOpenURL fallthrough guard. " +
                "If true is returned here, the OAuth code-exchange callback is swallowed and sign-in silently fails. " +
                "Mutant: only 'caloriest' scheme checked after the guard, but reversed-client-id slips through."
        )
        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: state must stay .idle for the Google reversed-client-id URL. " +
                "Mutant: state set to .failed on any unrecognised URL → spurious import error sheet."
        )
    }

    func test_shareImportCoordinator_caloriestrecipeFile_returnsTrueAndStateIsPending_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let dish = validDish(name: "Varenyky")
        let data = try RecipeShareLinkBuilder.payloadData(for: [dish])

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caloriestrecipe")
        try data.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let result = coordinator.handleIncoming(fileURL: tempURL)

        XCTAssertTrue(
            result,
            "Spec §7.8 AirDrop channel: a .caloriestrecipe file must be accepted by handleIncoming(fileURL:). " +
                "Returns true signals consumption to the onOpenURL/onContinueUserActivity handler. " +
                "Mutant: extension guard uses == instead of .lowercased() → fails on mixed-case extensions."
        )
        if case let .pending(dishes) = coordinator.state {
            XCTAssertEqual(
                dishes.count,
                1,
                "Spec §7.8: file payload decoded to one dish must yield .pending with count=1. " +
                    "Mutant: readDishes returns empty array → .pending([]) shows empty import sheet."
            )
            XCTAssertEqual(
                dishes[0].name,
                "Varenyky",
                "Spec §7.8: dish name must survive the file round-trip payloadData→handleIncoming(fileURL:)→.pending. " +
                    "Mutant: Data.init(contentsOf:) reads wrong bytes → decode throws → state .failed."
            )
        } else {
            XCTFail("Expected state .pending after valid .caloriestrecipe file; got \(coordinator.state)")
        }
    }

    func test_shareImportCoordinator_wrongExtensionFile_returnsFalseAndStateRemainsIdle_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("json")
        try Data("{}".utf8).write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let result = coordinator.handleIncoming(fileURL: tempURL)

        XCTAssertFalse(
            result,
            "Spec §7.8: a file with extension other than '.caloriestrecipe' must be rejected (returns false). " +
                "The app only imports its own UTI, not arbitrary JSON. " +
                "Mutant: extension check removed → any file triggers an import attempt."
        )
        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: state stays .idle when the file extension does not match. " +
                "Mutant: state set to .failed for wrong-extension files → spurious error sheet."
        )
    }

    func test_shareImportCoordinator_garbageBytesInCaloriestrecipeFile_returnsTrueAndStateIsFailed_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let garbage = Data([0xFF, 0xFE, 0x00, 0x01, 0xDE, 0xAD, 0xBE, 0xEF])

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caloriestrecipe")
        try garbage.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let result = coordinator.handleIncoming(fileURL: tempURL)

        XCTAssertTrue(
            result,
            "Spec §7.8 hostile input: a .caloriestrecipe file with garbage bytes must still return true — " +
                "it's our registered UTI, so the app owns the response. Returning false would pass it to the system " +
                "which has no handler. " +
                "Mutant: returns false on decode error → system shows 'unsupported file' instead of our error UI."
        )
        if case .failed = coordinator.state {
        } else {
            XCTFail(
                "Spec §7.8 hostile input: garbage bytes in .caloriestrecipe → state must be .failed " +
                    "(RecipeShareCodec.decode throws .malformed). Got \(coordinator.state). " +
                    "Mutant: error silently ignored → state stays .idle, import sheet never shown."
            )
        }
    }

    func test_shareImportCoordinator_clear_resetsToIdle_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let dish = validDish()
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [dish])
        _ = coordinator.handleIncoming(url: url)

        coordinator.clear()

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8 ShareImportCoordinator.clear(): must reset state to .idle so the import sheet " +
                "can be dismissed without leaving a stale .pending or .failed state. " +
                "Mutant: clear() is a no-op → state stays .pending, import sheet re-presented on next render."
        )
    }

    func test_shareImportCoordinator_clear_fromFailed_resetsToIdle_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let garbage = Data([0xFF, 0xFE, 0x00])
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caloriestrecipe")
        try garbage.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }
        _ = coordinator.handleIncoming(fileURL: tempURL)

        coordinator.clear()

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: clear() must work from .failed state as well as .pending. " +
                "Mutant: clear() only handles .pending case → .failed state persists."
        )
    }

    func test_shareImportCoordinator_initialState_isIdle_expectedFromSpec() {
        let coordinator = ShareImportCoordinator()

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: ShareImportCoordinator starts in .idle — no pending import on fresh launch. " +
                "Mutant: initial state is .pending([]) or .failed → import sheet fires on every cold launch."
        )
    }

    func test_shareImportCoordinator_validURL_hasPendingImportTrue_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: [validDish()])
        _ = coordinator.handleIncoming(url: url)

        XCTAssertTrue(
            coordinator.hasPendingImport,
            "Spec §7.8: hasPendingImport must be true when state == .pending. " +
                "Views gate the import sheet presentation on this property. " +
                "Mutant: hasPendingImport always returns false → import sheet never shown."
        )
    }

    func test_shareImportCoordinator_idle_hasPendingImportFalse_expectedFromSpec() {
        let coordinator = ShareImportCoordinator()

        XCTAssertFalse(
            coordinator.hasPendingImport,
            "Spec §7.8: hasPendingImport must be false when state == .idle. " +
                "Mutant: hasPendingImport always returns true → import sheet always shown on launch."
        )
    }

    func test_shareImportCoordinator_multipleDishes_url_pendingCarriesAllDishes_expectedFromSpec() throws {
        let coordinator = ShareImportCoordinator()
        let dishes = [validDish(name: "Borscht"), validDish(name: "Varenyky"), validDish(name: "Holubtsi")]
        let url = try RecipeShareLinkBuilder.customSchemeURL(for: dishes)

        _ = coordinator.handleIncoming(url: url)

        if case let .pending(decoded) = coordinator.state {
            XCTAssertEqual(
                decoded.count,
                3,
                "Spec §7.8: URL carrying 3 dishes must decode to .pending with count=3. " +
                    "Mutant: only first dish decoded → pending has count=1; two dishes silently dropped."
            )
        } else {
            XCTFail("Expected .pending for 3-dish URL; got \(coordinator.state)")
        }
    }
}
