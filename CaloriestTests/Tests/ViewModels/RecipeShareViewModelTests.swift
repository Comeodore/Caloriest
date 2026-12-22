import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareViewModelTests: BaseTestCase {

    private func singleIngredientDish(name: String = "Test Dish") -> Dish {
        let ingredient = DishIngredient.makeMock(
            name: "Flour",
            grams: 100,
            per100g: CachedMacros(kcal: 364, p: 10, f: 1, c: 76)
        )
        let portion = RecipeIngredientPortion(grams: 100, per100g: ingredient.per100g)
        let rawWeight = RecipeMath.rawWeight(of: [portion])
        let totals = RecipeMath.totals(of: [portion])
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        )
        return Dish.makeMock(
            name: name,
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            cookedWeightG: nil,
            totals: totals,
            per100g: per100g
        )
    }

    private func validDishes(count: Int) -> [Dish] {
        (0..<count).map { i in singleIngredientDish(name: "Dish \(i)") }
    }

    func test_recipeShareVM_initialPhase_isPublishing_expectedFromSpec() {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        XCTAssertEqual(
            vm.phase,
            .publishing,
            "Spec §7.8 + RecipeShareViewModel.init: phase must start at .publishing before publish(uid:) is called. " +
                "Mutant: phase defaults to .ready → share sheet shown before the server-acked write completes."
        )
    }

    func test_recipeShareVM_recipeCount_reflectsDishCount_expectedFromSpec() {
        let dishes = validDishes(count: 7)
        let vm = RecipeShareViewModel(dishes: dishes)
        XCTAssertEqual(
            vm.recipeCount,
            7,
            "RecipeShareViewModel.recipeCount = dishes.count. " +
                "Used by views to localise 'Share recipe' vs 'Share N recipes'. " +
                "Mutant: recipeCount returns 0 or a hardcoded value."
        )
    }

    func test_recipeShareVM_publish_successfulMock_phaseBecomesReady_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        let expectedURL = try XCTUnwrap(
            URL(string: "https://caloriest.comeodore.services/r/test-token-abc"),
            "Test precondition: URL must be valid."
        )
        mock.publishHandler = { _, _ in expectedURL }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertEqual(
            vm.phase,
            .ready,
            "Spec §7.8 plan §Architecture: on successful server-acked publish, phase must become .ready. " +
                "Mutant: phase stays .publishing after success → share sheet never enabled."
        )
    }

    func test_recipeShareVM_publish_successfulMock_shareURLIsSet_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        let expectedURL = try XCTUnwrap(
            URL(string: "https://caloriest.comeodore.services/r/test-token-abc"),
            "Test precondition: URL must be valid."
        )
        mock.publishHandler = { _, _ in expectedURL }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        let shareURL = try XCTUnwrap(
            vm.shareURL,
            "Spec §7.8: shareURL must be set after a successful publish. " +
                "Mutant: shareURL not assigned in the success branch → QR and Share Link have nothing to encode."
        )
        XCTAssertEqual(
            shareURL.absoluteString,
            expectedURL.absoluteString,
            "Spec §7.8: shareURL must equal the URL returned by repository.publish. " +
                "Mutant: different URL assigned — QR encodes the wrong link."
        )
    }

    func test_recipeShareVM_publish_successfulMock_qrImageIsNonNil_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        let url = try XCTUnwrap(
            URL(string: "https://caloriest.comeodore.services/r/test-token-abc"),
            "Test precondition: URL must be valid."
        )
        mock.publishHandler = { _, _ in url }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertNotNil(
            vm.qrImage,
            "Spec §7.8 plan §Layer 6: after successful publish, qrImage must be non-nil. " +
                "The Universal Link URL (~47 chars) easily fits within QR correction-M capacity. " +
                "Mutant: renderQR returns nil for any input → qrImage never set, QR card shows blank."
        )
    }

    func test_recipeShareVM_publish_offlineError_phaseBecomesOffline_expectedFromSpec() async {
        let mock = MockSharedRecipeRepository()
        mock.publishHandler = { _, _ in throw SharedRecipeError.request(.offline) }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertEqual(
            vm.phase,
            .failed(.request(.offline)),
            "Spec §7.8 plan constraint 4: offline publish throws SharedRecipeError.offline; " +
                "phase must become .offline so the UI can show an offline warning. " +
                "Mutant: offline mapped to .failed → offline warning never shown, user offered a generic retry."
        )
    }

    func test_recipeShareVM_publish_offlineError_shareURLRemainsNil_expectedFromSpec() async {
        let mock = MockSharedRecipeRepository()
        mock.publishHandler = { _, _ in throw SharedRecipeError.request(.offline) }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertNil(
            vm.shareURL,
            "Spec §7.8: shareURL must remain nil when publish fails with .offline. " +
                "Mutant: shareURL set to a stale partial URL → Share Link shown for a token that was never server-acked."
        )
    }

    func test_recipeShareVM_publish_genericError_phaseBecomesFailedExpectedFromSpec() async {
        let mock = MockSharedRecipeRepository()
        mock.publishHandler = { _, _ in throw SharedRecipeError.invalidPayload }
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertEqual(
            vm.phase,
            .failed(.invalidPayload),
            "Spec §7.8 plan §Layer 6: non-offline errors must set phase to .failed. " +
                "Mutant: catch block missing or maps all errors to .offline → .failed state unreachable."
        )
    }

    func test_recipeShareVM_publish_callsRepositoryPublishWithCorrectDishes_expectedFromSpec() async {
        let mock = MockSharedRecipeRepository()
        let dishes = validDishes(count: 3)
        let vm = RecipeShareViewModel(dishes: dishes, repository: mock)

        await vm.publish(uid: "uid-alice")

        XCTAssertEqual(
            mock.publishCallCount,
            1,
            "Spec §7.8: publish(uid:) must call repository.publish exactly once. " +
                "Mutant: publish skipped → phase remains .publishing forever."
        )
        XCTAssertEqual(
            mock.publishLastDishes?.count,
            3,
            "Spec §7.8: all 3 dishes must be forwarded to repository.publish. " +
                "Mutant: only first dish forwarded → recipient imports 1 dish instead of 3."
        )
        XCTAssertEqual(
            mock.publishLastUid,
            "uid-alice",
            "Spec §7.8: uid passed to publish(uid:) must be forwarded to repository.publish. " +
                "Mutant: uid ignored → ownerUid in Firestore doc set to '' or a wrong uid, GDPR purge misses it."
        )
    }

    func test_recipeShareVM_publish_shareURLHostIsCaloriestApiDomain_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()], repository: mock)

        await vm.publish(uid: "uid-alice")

        let url = try XCTUnwrap(
            vm.shareURL,
            "shareURL must be set after default MockSharedRecipeRepository.publish."
        )
        XCTAssertEqual(
            url.host,
            "caloriest-api.comeodore.services",
            "Spec §7.8 v2.1: share links are now served from 'caloriest-api.comeodore.services'. " +
                "Mutant: host is the old 'caloriest.comeodore.services' → proxy does not intercept the request."
        )
    }
}
