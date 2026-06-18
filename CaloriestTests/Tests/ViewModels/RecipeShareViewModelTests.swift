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

    func test_recipeShareVM_oneDish_prepare_qrImageIsNonNil_expectedFromSpec() {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        vm.prepare()
        XCTAssertNotNil(
            vm.qrImage,
            "Spec §7.8 + RecipeShareViewModel.prepareQR: a valid single-dish payload produces a QR image via " +
                "CIFilter.qrCodeGenerator; nil means the encode or render path failed silently. " +
                "Mutant: renderQR returns nil for any non-empty input → qrImage never set."
        )
    }

    func test_recipeShareVM_oneDish_prepare_fileURLIsNonNil_expectedFromSpec() {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        vm.prepare()
        XCTAssertNotNil(
            vm.fileURL,
            "Spec §7.8 + RecipeShareViewModel.prepareFile: a valid dish must produce a .caloriestrecipe file URL. " +
                "Mutant: data.write throws silently and fileURL is never set."
        )
    }

    func test_recipeShareVM_oneDish_prepare_fileURLHasCaloriestrecipeExtension_expectedFromSpec() throws {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        vm.prepare()
        let url = try XCTUnwrap(vm.fileURL, "fileURL must be set for a valid dish (see prior test).")
        XCTAssertEqual(
            url.pathExtension,
            "caloriestrecipe",
            "Spec §7.8 AirDrop channel: the file must carry the .caloriestrecipe extension " +
                "(registered UTI so iOS routes it to the import handler). " +
                "Mutant: extension omitted or set to .json → system does not invoke the import handler."
        )
    }

    func test_recipeShareVM_oneDish_prepare_fileNameIsSingularRecipeCaloriestrecipe_expectedFromSpec() throws {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        vm.prepare()
        let url = try XCTUnwrap(vm.fileURL)
        XCTAssertEqual(
            url.lastPathComponent,
            "Recipe.caloriestrecipe",
            "RecipeShareViewModel.prepareFile: dishes.count == 1 → 'Recipe.caloriestrecipe' (singular). " +
                "Mutant: always uses plural 'Recipes' → wrong filename for a single-recipe share."
        )
    }

    func test_recipeShareVM_oneDish_prepare_encodeFailedIsFalse_expectedFromSpec() {
        let vm = RecipeShareViewModel(dishes: [singleIngredientDish()])
        vm.prepare()
        XCTAssertFalse(
            vm.encodeFailed,
            "Spec §7.8: a valid single dish must not trigger the encode-error state. " +
                "Mutant: encodeFailed is set to true unconditionally in prepareQR/prepareFile."
        )
    }

    func test_recipeShareVM_oneDish_prepare_fileDataRoundTripsViaDecodeData_expectedFromSpec() throws {
        let dish = singleIngredientDish(name: "Round-trip Dish")
        let vm = RecipeShareViewModel(dishes: [dish])
        vm.prepare()
        let url = try XCTUnwrap(vm.fileURL, "fileURL must be set for a valid dish.")
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        let decoded = try RecipeShareLinkBuilder.decode(data: data)
        XCTAssertEqual(
            decoded.count,
            1,
            "Spec §7.8: file produced by prepareFile must decode to exactly 1 dish. " +
                "Mutant: file written with wrong encoding → decode returns empty array or throws."
        )
        XCTAssertEqual(
            decoded[0].name,
            "Round-trip Dish",
            "Spec §7.8: dish name must survive the prepareFile → decode(data:) round-trip (ties the " +
                "UI artifact to the Phase-1 codec). " +
                "Mutant: file written with wrong encoding → name corrupted or missing."
        )
    }

    func test_recipeShareVM_manyDishes_prepare_qrImageAndFileURLBothNonNil_expectedFromSpec() {
        let dishes = validDishes(count: 5)
        let vm = RecipeShareViewModel(dishes: dishes)
        vm.prepare()
        XCTAssertNotNil(
            vm.qrImage,
            "Spec §7.8: 5 dishes (≤15 cap) must produce a QR image. " +
                "Mutant: multi-dish path errors out silently."
        )
        XCTAssertNotNil(
            vm.fileURL,
            "Spec §7.8: 5 dishes (≤15 cap) must produce a file URL. " +
                "Mutant: multi-dish file write skipped."
        )
    }

    func test_recipeShareVM_manyDishes_prepare_fileNameIsPluralRecipesCaloriestrecipe_expectedFromSpec() throws {
        let vm = RecipeShareViewModel(dishes: validDishes(count: 3))
        vm.prepare()
        let url = try XCTUnwrap(vm.fileURL)
        XCTAssertEqual(
            url.lastPathComponent,
            "Recipes.caloriestrecipe",
            "RecipeShareViewModel.prepareFile: dishes.count > 1 → 'Recipes.caloriestrecipe' (plural). " +
                "Mutant: always uses singular 'Recipe' → misleading filename for multi-recipe share."
        )
    }

    func test_recipeShareVM_manyDishes_prepare_fileRoundTripsAllDishes_expectedFromSpec() throws {
        let count = 3
        let dishes = validDishes(count: count)
        let vm = RecipeShareViewModel(dishes: dishes)
        vm.prepare()
        let url = try XCTUnwrap(vm.fileURL)
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        let decoded = try RecipeShareLinkBuilder.decode(data: data)
        XCTAssertEqual(
            decoded.count,
            count,
            "Spec §7.8: file must decode back to exactly \(count) dishes. " +
                "Mutant: only first dish encoded → decoded.count = 1."
        )
    }

    func test_recipeShareVM_sixteenDishes_prepare_encodeFailedIsTrue_expectedFromSpec() {
        let dishes = validDishes(count: 16)
        let vm = RecipeShareViewModel(dishes: dishes)
        vm.prepare()
        XCTAssertTrue(
            vm.encodeFailed,
            "Spec §7.8: RecipeShareCodec.encode throws .tooManyRecipes for 16 dishes (cap = 15); " +
                "the VM must surface this as encodeFailed = true — NOT a crash, NOT silent nil. " +
                "Mutant: catch block swallows the error; encodeFailed stays false and the UI shows a blank QR."
        )
    }

    func test_recipeShareVM_sixteenDishes_prepare_qrImageIsNil_expectedFromSpec() {
        let dishes = validDishes(count: 16)
        let vm = RecipeShareViewModel(dishes: dishes)
        vm.prepare()
        XCTAssertNil(
            vm.qrImage,
            "Spec §7.8: encode error path must not produce a QR image. " +
                "Mutant: renderQR called before the guard throws, leaving a stale image in qrImage."
        )
    }

    func test_recipeShareVM_sixteenDishes_prepare_fileURLIsNil_expectedFromSpec() {
        let dishes = validDishes(count: 16)
        let vm = RecipeShareViewModel(dishes: dishes)
        vm.prepare()
        XCTAssertNil(
            vm.fileURL,
            "Spec §7.8: encode error path must not produce a file URL. " +
                "Mutant: payloadData called before the guard throws, writing a partial file."
        )
    }

    func test_recipeShareVM_recipeCount_reflectsDishCount_expectedFromSpec() {
        let dishes = validDishes(count: 7)
        let vm = RecipeShareViewModel(dishes: dishes)
        XCTAssertEqual(
            vm.recipeCount,
            7,
            "RecipeShareViewModel.recipeCount = dishes.count. Used by views to localise 'Share recipe' vs " +
                "'Share N recipes'. Mutant: recipeCount returns 0 or a hardcoded value."
        )
    }
}
