import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareCodecTests: BaseTestCase {

    private func makeDish(
        name: String = "Test Dish",
        emoji: String? = nil,
        ingredients: [DishIngredient] = [DishIngredient.makeMock()],
        rawWeightG: Double = 100,
        cookedWeightG: Double? = nil,
        totals: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        per100g: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        isLiquid: Bool? = nil
    ) -> Dish {
        Dish(
            id: nil,
            name: name,
            emoji: emoji,
            ingredients: ingredients,
            rawWeightG: rawWeightG,
            cookedWeightG: cookedWeightG,
            totals: totals,
            per100g: per100g,
            isLiquid: isLiquid,
            createdAt: nil,
            updatedAt: nil
        )
    }

    private func makeIngredient(
        name: String = "Ingredient",
        brand: String? = nil,
        grams: Double = 100,
        per100g: CachedMacros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10),
        isLiquid: Bool? = nil,
        emoji: String? = nil
    ) -> DishIngredient {
        DishIngredient(
            ingredientId: nil,
            name: name,
            brand: brand,
            grams: grams,
            per100g: per100g,
            isLiquid: isLiquid,
            emoji: emoji
        )
    }

    private func rafDish() -> Dish {
        let ingredients = [
            makeIngredient(
                name: "Espresso",
                grams: 40,
                per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)
            ),
            makeIngredient(
                name: "Cream 20%",
                grams: 100,
                per100g: CachedMacros(kcal: 207, p: 2.8, f: 20, c: 3.7)
            ),
            makeIngredient(
                name: "Vanilla sugar",
                grams: 15,
                per100g: CachedMacros(kcal: 400, p: 0, f: 0, c: 99.8)
            )
        ]
        let portions = ingredients.map {
            RecipeIngredientPortion(grams: $0.grams, per100g: $0.per100g)
        }
        let totals = RecipeMath.totals(of: portions)
        let rawWeight = RecipeMath.rawWeight(of: portions)
        let effective = RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        let per100g = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        return makeDish(
            name: "Raf Coffee",
            emoji: "☕",
            ingredients: ingredients,
            rawWeightG: rawWeight,
            cookedWeightG: nil,
            totals: totals,
            per100g: per100g,
            isLiquid: true
        )
    }

    private func encodedPayloadFor(_ dishes: [Dish]) throws -> String {
        try RecipeShareCodec.encode(dishes)
    }

    private func base64urlEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func test_encode_emptyDishes_throwsEmpty_expectedFromSpec() throws {
        XCTAssertThrowsError(try RecipeShareCodec.encode([])) { error in
            XCTAssertEqual(error as? RecipeShareError, .empty,
                           "ADR recipe-sharing.md: empty selection → .empty error; mutant: codec skips the empty guard.")
        }
    }

    func test_encode_sixteenDishes_throwsTooManyRecipes_expectedFromSpec() throws {
        let dishes = (0..<16).map { i in makeDish(name: "Dish \(i)") }
        XCTAssertThrowsError(try RecipeShareCodec.encode(dishes)) { error in
            XCTAssertEqual(error as? RecipeShareError, .tooManyRecipes,
                           "ADR recipe-sharing.md, CLAUDE.md §7.8: cap is ≤15; 16 → .tooManyRecipes. " +
                               "Mutant: off-by-one accepts 16.")
        }
    }

    func test_encode_fifteenDishes_succeeds_expectedFromSpec() throws {
        let dishes = (0..<15).map { i in makeDish(name: "Dish \(i)") }
        XCTAssertNoThrow(
            try RecipeShareCodec.encode(dishes),
            "ADR recipe-sharing.md, CLAUDE.md §7.8: exactly 15 dishes is within the cap. " +
                "Mutant: cap treated as 14 rejects this."
        )
    }

    func test_encode_dishWith41Ingredients_throwsTooManyIngredients_expectedFromSpec() throws {
        let ingredients = (0..<41).map { i in
            makeIngredient(name: "Ingredient \(i)")
        }
        let dish = makeDish(name: "Overcrowded", ingredients: ingredients)
        XCTAssertThrowsError(try RecipeShareCodec.encode([dish])) { error in
            XCTAssertEqual(error as? RecipeShareError, .tooManyIngredients,
                           "CLAUDE.md §7.8, RecipeMath.ingredientCountRange.upperBound=40: 41 ingredients → " +
                               ".tooManyIngredients. Mutant: off-by-one accepts 41.")
        }
    }

    func test_encode_dishWith40Ingredients_succeeds_expectedFromSpec() throws {
        let ingredients = (0..<40).map { i in
            makeIngredient(name: "Ingredient \(i)")
        }
        let dish = makeDish(
            name: "Full dish",
            ingredients: ingredients,
            rawWeightG: 4000,
            totals: CachedMacros(kcal: 4000, p: 200, f: 80, c: 400),
            per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 10)
        )
        XCTAssertNoThrow(
            try RecipeShareCodec.encode([dish]),
            "CLAUDE.md §7.8, RecipeMath.ingredientCountRange.upperBound=40: exactly 40 is within the cap. " +
                "Mutant: cap treated as 39 rejects this."
        )
    }

    func test_roundTrip_singleDishNoCooked_preservesNameEmojiIngredients_expectedFromSpec() throws {
        let original = rafDish()
        let payload = try RecipeShareCodec.encode([original])
        let decoded = try RecipeShareCodec.decode(payload)

        let dish = try XCTUnwrap(decoded.first, "ADR: encode→decode of one dish must yield one dish.")
        XCTAssertEqual(dish.name, "Raf Coffee",
                       "ADR recipe-sharing.md: name must survive encode→zlib→base64url→decode round-trip. " +
                           "Mutant: name field mapped to wrong CodingKey.")
        XCTAssertEqual(dish.emoji, "☕",
                       "ADR: emoji field must survive the round-trip. Mutant: emoji field dropped.")
        XCTAssertEqual(dish.ingredients.count, 3,
                       "ADR: ingredient count must be preserved. Mutant: ingredients array truncated.")
        XCTAssertEqual(dish.isLiquid, true,
                       "ADR: isLiquid flag must survive the round-trip. Mutant: isLiquid always decoded as nil.")
        XCTAssertNil(dish.cookedWeightG,
                     "ADR: nil cookedWeightG must decode as nil (FIXED mode). Mutant: nil stored as 0.")
        let ing0 = dish.ingredients[0]
        XCTAssertEqual(ing0.name, "Espresso",
                       "ADR: first ingredient name must survive. Mutant: ingredients reordered.")
        XCTAssertEqual(ing0.grams, 40, accuracy: 0.001,
                       "ADR: ingredient grams must survive. Mutant: grams field uses wrong CodingKey.")
        XCTAssertEqual(ing0.per100g.kcal, 5, accuracy: 0.001,
                       "ADR: ingredient per100g.kcal must survive. Mutant: per100g mapped to wrong field.")
    }

    func test_roundTrip_cyrillicName_utf8Fidelity_expectedFromSpec() throws {
        let cyrillicName = "Грецький горіховий торт"
        let ingredient = makeIngredient(
            name: "Волоські горіхи",
            brand: "Україна",
            grams: 150,
            per100g: CachedMacros(kcal: 654, p: 15.2, f: 65.2, c: 7.0)
        )
        let portions = [RecipeIngredientPortion(grams: 150, per100g: ingredient.per100g)]
        let rawWeight = RecipeMath.rawWeight(of: portions)
        let totals = RecipeMath.totals(of: portions)
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        )
        let dish = makeDish(
            name: cyrillicName,
            emoji: "🎂",
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            totals: totals,
            per100g: per100g
        )

        let payload = try RecipeShareCodec.encode([dish])
        let decoded = try RecipeShareCodec.decode(payload)
        let result = try XCTUnwrap(decoded.first)

        XCTAssertEqual(result.name, cyrillicName,
                       "ADR recipe-sharing.md payload-size table uses Ukrainian/Cyrillic names: " +
                           "Cyrillic UTF-8 must survive JSON→zlib→base64url round-trip without corruption. " +
                           "Mutant: non-ASCII stripped by a base64 variant using wrong charset.")
        XCTAssertEqual(result.ingredients[0].name, "Волоські горіхи",
                       "ADR: ingredient Cyrillic name must also survive.")
        XCTAssertEqual(result.ingredients[0].brand, "Україна",
                       "ADR: Cyrillic brand must survive.")
    }

    func test_roundTrip_cookedWeightSet_vs_nil_expectedFromSpec() throws {
        let ingredientA = makeIngredient(
            name: "Pasta",
            grams: 200,
            per100g: CachedMacros(kcal: 357, p: 12.5, f: 1.5, c: 72.0)
        )
        let ingredientB = makeIngredient(
            name: "Sauce",
            grams: 100,
            per100g: CachedMacros(kcal: 60, p: 2.0, f: 3.0, c: 5.0)
        )
        let portions = [ingredientA, ingredientB].map {
            RecipeIngredientPortion(grams: $0.grams, per100g: $0.per100g)
        }
        let rawWeight = RecipeMath.rawWeight(of: portions)
        let cookedWeight: Double = 280
        let totals = RecipeMath.totals(of: portions)
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cookedWeight)
        )
        let dishWithCooked = makeDish(
            name: "Pasta with Sauce",
            ingredients: [ingredientA, ingredientB],
            rawWeightG: rawWeight,
            cookedWeightG: cookedWeight,
            totals: totals,
            per100g: per100g
        )
        let dishWithoutCooked = makeDish(
            name: "Plain Pasta",
            ingredients: [ingredientA],
            rawWeightG: 200,
            cookedWeightG: nil,
            totals: RecipeMath.totals(of: [RecipeIngredientPortion(grams: 200, per100g: ingredientA.per100g)]),
            per100g: RecipeMath.per100g(
                totals: RecipeMath.totals(of: [RecipeIngredientPortion(grams: 200, per100g: ingredientA.per100g)]),
                effectiveWeight: 200
            )
        )

        let payload = try RecipeShareCodec.encode([dishWithCooked, dishWithoutCooked])
        let decoded = try RecipeShareCodec.decode(payload)

        let decodedCookedWeight = try XCTUnwrap(
            decoded[0].cookedWeightG,
            "ADR recipe-sharing.md §Key enabling fact: cookedWeightG must survive. " +
                "Mutant: optional Double field always decoded as nil."
        )
        XCTAssertEqual(decodedCookedWeight, cookedWeight, accuracy: 0.001,
                       "ADR: cookedWeightG value must equal the original 280 g.")
        XCTAssertNil(decoded[1].cookedWeightG,
                     "ADR: nil cookedWeightG (FIXED recipe) must remain nil. " +
                         "Mutant: nil serialised as 0 and decoded back as a non-nil 0.")
    }

    func test_honestNumbers_bogusStoredMacrosDiscarded_totalsRecomputedByRecipeMath_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Bread",
            grams: 200,
            per100g: CachedMacros(kcal: 265, p: 9.0, f: 3.2, c: 49.0)
        )
        let bogusZeroMacros = CachedMacros.zero
        let dishWithBogusValues = makeDish(
            name: "Honest Bread",
            ingredients: [ingredient],
            rawWeightG: 200,
            cookedWeightG: nil,
            totals: bogusZeroMacros,
            per100g: bogusZeroMacros
        )

        let payload = try RecipeShareCodec.encode([dishWithBogusValues])
        let decoded = try RecipeShareCodec.decode(payload)
        let dish = try XCTUnwrap(decoded.first)

        let portion = RecipeIngredientPortion(grams: 200, per100g: ingredient.per100g)
        let expectedTotals = RecipeMath.totals(of: [portion])
        let expectedPer100g = RecipeMath.per100g(
            totals: expectedTotals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: 200, cookedWeightG: nil)
        )

        XCTAssertEqual(dish.totals.kcal, expectedTotals.kcal, accuracy: 0.01,
                       "ADR recipe-sharing.md §Consequences: 'Import recomputes totals/per100g via RecipeMath — " +
                           "the sender's numbers are never trusted.' Hand-derived: 200 g bread @265 kcal/100g = " +
                           "530 kcal; sender stored 0; decode MUST yield 530 from RecipeMath. " +
                           "Mutant: decode copies sender's bogus totals directly.")
        XCTAssertEqual(dish.totals.p, expectedTotals.p, accuracy: 0.01,
                       "Hand-derived: protein = 200 × 0.09 = 18 g. Bogus stored = 0. Must be 18 after decode.")
        XCTAssertEqual(dish.totals.f, expectedTotals.f, accuracy: 0.01,
                       "Hand-derived: fat = 200 × 0.032 = 6.4 g. Must be 6.4 after decode.")
        XCTAssertEqual(dish.totals.c, expectedTotals.c, accuracy: 0.01,
                       "Hand-derived: carbs = 200 × 0.49 = 98 g. Must be 98 after decode.")

        XCTAssertEqual(dish.per100g.kcal, expectedPer100g.kcal, accuracy: 0.01,
                       "Hand-derived: per100g.kcal = 530 × 100 / 200 = 265 kcal. Bogus stored = 0. " +
                           "Must be 265 after decode. Mutant: decode copies sender's bogus per100g.")
        XCTAssertEqual(dish.per100g.p, expectedPer100g.p, accuracy: 0.01,
                       "Hand-derived: per100g.p = 18 × 100 / 200 = 9 g.")
        XCTAssertEqual(dish.per100g.f, expectedPer100g.f, accuracy: 0.01,
                       "Hand-derived: per100g.f = 6.4 × 100 / 200 = 3.2 g.")
        XCTAssertEqual(dish.per100g.c, expectedPer100g.c, accuracy: 0.01,
                       "Hand-derived: per100g.c = 98 × 100 / 200 = 49 g.")
    }

    func test_honestNumbers_doubledTotals_discardedAndRecomputed_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Oats",
            grams: 100,
            per100g: CachedMacros(kcal: 389, p: 16.9, f: 6.9, c: 66.3)
        )
        let doubledBogusKcal: Double = 778
        let dishWithDoubledValues = makeDish(
            name: "Oatmeal",
            ingredients: [ingredient],
            rawWeightG: 100,
            cookedWeightG: nil,
            totals: CachedMacros(kcal: doubledBogusKcal, p: 33.8, f: 13.8, c: 132.6),
            per100g: CachedMacros(kcal: doubledBogusKcal, p: 33.8, f: 13.8, c: 132.6)
        )

        let payload = try RecipeShareCodec.encode([dishWithDoubledValues])
        let decoded = try RecipeShareCodec.decode(payload)
        let dish = try XCTUnwrap(decoded.first)

        let expectedKcal: Double = 389
        XCTAssertEqual(dish.totals.kcal, expectedKcal, accuracy: 0.01,
                       "ADR §Consequences: sender doubled the kcal (778 instead of 389). " +
                           "Hand-derived from RecipeMath: 100 g oats @389 kcal/100g = 389 kcal total. " +
                           "Decode MUST recompute from ingredients and discard the doubled value. " +
                           "Mutant: decode copies the sender's inflated totals directly.")
    }

    func test_decode_emptyString_throwsEmpty_expectedFromSpec() throws {
        XCTAssertThrowsError(try RecipeShareCodec.decode("")) { error in
            XCTAssertEqual(error as? RecipeShareError, .empty,
                           "ADR recipe-sharing.md §Consequences: empty payload → .empty. " +
                               "Mutant: empty check missing → decode proceeds, crashes.")
        }
    }

    func test_decode_whitespaceOnly_throwsEmpty_expectedFromSpec() throws {
        XCTAssertThrowsError(try RecipeShareCodec.decode("   \n\t  ")) { error in
            XCTAssertEqual(error as? RecipeShareError, .empty,
                           "ADR: whitespace-only payload trims to empty → .empty. " +
                               "Mutant: trim not applied; whitespace treated as data → .malformed.")
        }
    }

    func test_decode_garbageBase64_throwsMalformed_expectedFromSpec() throws {
        XCTAssertThrowsError(try RecipeShareCodec.decode("!!!notbase64!!!")) { error in
            XCTAssertEqual(error as? RecipeShareError, .malformed,
                           "ADR §Consequences 'hardened against hostile payloads': invalid base64url → .malformed. " +
                               "Mutant: base64 failure rethrows a generic error.")
        }
    }

    func test_decode_validBase64ButNotZlib_throwsMalformed_expectedFromSpec() throws {
        let notZlib = Data("This is not zlib-compressed data at all".utf8)
        let base64only = notZlib.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        XCTAssertThrowsError(try RecipeShareCodec.decode(base64only)) { error in
            XCTAssertEqual(error as? RecipeShareError, .malformed,
                           "ADR §Consequences: valid base64url that is not zlib → .malformed. " +
                               "Mutant: zlib failure throws .invalidValue or crashes.")
        }
    }

    func test_decode_validBase64ZlibButInvalidJSON_throwsMalformed_expectedFromSpec() throws {
        let invalidJSON = Data("not json at all".utf8)
        let compressed = try (invalidJSON as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .malformed,
                           "ADR §Consequences: valid base64url+zlib but non-JSON content → .malformed. " +
                               "Mutant: JSON decode failure propagates as a raw DecodingError, not .malformed.")
        }
    }

    func test_decode_versionTwo_throwsUnsupportedVersion2_expectedFromSpec() throws {
        let envelope: [String: Any] = [
            "v": 2,
            "d": [[
                "n": "Some dish",
                "ing": [[
                    "n": "ingredient",
                    "g": 100.0,
                    "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
                ]],
                "raw": 100.0,
                "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]]
        ]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .unsupportedVersion(2),
                           "ADR §Consequences: 'unknown version → typed error'. v=2 must throw " +
                               ".unsupportedVersion(2), not .malformed or a crash. " +
                               "Mutant: version check omitted → v2 envelope decoded as v1 (wrong semantic).")
        }
    }

    func test_decode_zeroGrams_throwsInvalidValue_expectedFromSpec() throws {
        let dishDict: [String: Any] = [
            "n": "dish",
            "ing": [[
                "n": "zero-gram ingredient",
                "g": 0.0,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": 0.0,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
        let envelope: [String: Any] = ["v": 1, "d": [dishDict]]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR §Consequences: reject invalid values; grams must be > 0 " +
                               "(RecipeShareCodec.finitePositive: value > 0). 0.0 grams → .invalidValue. " +
                               "Mutant: zero-gram ingredient silently accepted; RecipeMath rawWeight = 0 → " +
                               "effectiveWeight = 0 → per100g division-by-zero guard returns .zero.")
        }
    }

    func test_decode_negativeGrams_throwsInvalidValue_expectedFromSpec() throws {
        let dishDict: [String: Any] = [
            "n": "dish",
            "ing": [[
                "n": "negative ingredient",
                "g": -50.0,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": -50.0,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
        let envelope: [String: Any] = ["v": 1, "d": [dishDict]]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR §Consequences: 'reject... negative... macros' — applies to grams too " +
                               "(RecipeShareCodec.finitePositive: value > 0). " +
                               "Mutant: negative grams accepted; RecipeMath totals undercount.")
        }
    }

    func test_decode_negativeKcal_throwsInvalidValue_expectedFromSpec() throws {
        let dishDict: [String: Any] = [
            "n": "dish",
            "ing": [[
                "n": "bad macros",
                "g": 100.0,
                "p": ["k": -50.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": 100.0,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
        let envelope: [String: Any] = ["v": 1, "d": [dishDict]]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR §Consequences: 'reject NaN/negative macros' (RecipeShareCodec.finiteNonNegative). " +
                               "Mutant: negative kcal passes; RecieMath totals produce negative totals.kcal.")
        }
    }

    func test_decode_emptyDishName_throwsInvalidValue_expectedFromSpec() throws {
        let dishDict: [String: Any] = [
            "n": "   ",
            "ing": [[
                "n": "ingredient",
                "g": 100.0,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": 100.0,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
        let envelope: [String: Any] = ["v": 1, "d": [dishDict]]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR §Consequences: whitespace-only dish name trims to empty → .invalidValue " +
                               "(RecipeShareCodec.sanitizedDish: guard !name.isEmpty). " +
                               "Mutant: empty names accepted; UI displays nameless recipes.")
        }
    }

    func test_decode_maxIngredientsConstant_matches40_expectedFromSpec() {
        XCTAssertEqual(
            RecipeShareCodec.maxIngredientsPerDish, 40,
            "CLAUDE.md §7.8: cap on ingredients is ≤40/dish (mirrors RecipeMath.ingredientCountRange.upperBound). " +
                "Mutant: constant drifts from spec without failing the cap tests (the cap tests use the constant directly)."
        )
    }

    func test_decode_maxRecipesConstant_matches15_expectedFromSpec() {
        XCTAssertEqual(
            RecipeShareCodec.maxRecipes, 15,
            "ADR recipe-sharing.md, CLAUDE.md §7.8: soft cap is ≤15 recipes per share. " +
                "Mutant: constant changed to 10 — above tests catch it via count, but this guards the constant itself."
        )
    }

    func test_roundTrip_ingredientBrand_preserved_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Olive Oil",
            brand: "Corona",
            grams: 15,
            per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0)
        )
        let portions = [RecipeIngredientPortion(grams: 15, per100g: ingredient.per100g)]
        let rawWeight = RecipeMath.rawWeight(of: portions)
        let totals = RecipeMath.totals(of: portions)
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        )
        let dish = makeDish(
            name: "Dressed Salad",
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            totals: totals,
            per100g: per100g
        )

        let payload = try RecipeShareCodec.encode([dish])
        let decoded = try RecipeShareCodec.decode(payload)
        let decodedIngredient = try XCTUnwrap(decoded.first?.ingredients.first)

        XCTAssertEqual(decodedIngredient.brand, "Corona",
                       "ADR: DishIngredient.brand must survive round-trip (RecipeShareIngredient CodingKey 'b'). " +
                           "Mutant: brand field dropped or mapped to wrong key → nil on decode.")
    }

    func test_roundTrip_rescaledDish_rawWeightRecomputedFromIngredients_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Chicken",
            grams: 500,
            per100g: CachedMacros(kcal: 165, p: 31, f: 3.6, c: 0)
        )
        let cookedWeightG: Double = 380
        let portion = RecipeIngredientPortion(grams: 500, per100g: ingredient.per100g)
        let rawWeight = RecipeMath.rawWeight(of: [portion])
        let totals = RecipeMath.totals(of: [portion])
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cookedWeightG)
        )
        let dish = makeDish(
            name: "Roast Chicken",
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            cookedWeightG: cookedWeightG,
            totals: totals,
            per100g: per100g
        )

        let payload = try RecipeShareCodec.encode([dish])
        let decoded = try RecipeShareCodec.decode(payload)
        let decodedDish = try XCTUnwrap(decoded.first)

        XCTAssertEqual(decodedDish.rawWeightG, 500, accuracy: 0.001,
                       "ADR §Key enabling fact: rawWeightG is recomputed from Σ ingredient grams during decode. " +
                           "Hand-derived: Σ grams = 500. Mutant: rawWeightG taken from wire value, not recomputed.")
        let decodedCooked = try XCTUnwrap(
            decodedDish.cookedWeightG,
            "ADR: cookedWeightG must survive for RESCALED mode to be preserved."
        )
        XCTAssertEqual(decodedCooked, cookedWeightG, accuracy: 0.001,
                       "ADR: cookedWeightG value must equal the original 380 g.")
        XCTAssertEqual(decodedDish.per100g.kcal, per100g.kcal, accuracy: 0.01,
                       "ADR honest-numbers: per100g.kcal recomputed from RecipeMath. " +
                           "Hand-derived: totals.kcal = 500 × 1.65 = 825; " +
                           "effectiveWeight = 380 (cooked); per100g.kcal = 825 × 100 / 380 = 217.1...")
    }

    private func makeEnvelopePayload(_ dishDict: [String: Any]) throws -> String {
        let envelope: [String: Any] = ["v": 1, "d": [dishDict]]
        let json = try JSONSerialization.data(withJSONObject: envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        return base64urlEncode(compressed)
    }

    private func makeDishDict(grams: Double) -> [String: Any] {
        [
            "n": "dish",
            "ing": [[
                "n": "ingredient",
                "g": grams,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": grams,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
    }

    private func makeDishDictWithCookedWeight(_ cookedWeightG: Double) -> [String: Any] {
        [
            "n": "dish",
            "ing": [[
                "n": "ingredient",
                "g": 100.0,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": 100.0,
            "ck": cookedWeightG,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
    }

    func test_decode_gramsJustBelowLowerBound_0point5_throwsInvalidValue_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDict(grams: 0.5))
        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.gramsRange = 1...5000 (RecipeMath.swift). " +
                               "Hand-derived: 0.5 < 1 → outside ClosedRange → gramsInRange throws .invalidValue. " +
                               "Mutant: lower bound check uses > instead of >=, accepts 0.5.")
        }
    }

    func test_decode_gramsAtLowerBound_1_decodesSuccessfully_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDict(grams: 1.0))
        XCTAssertNoThrow(
            try RecipeShareCodec.decode(payload),
            "RecipeMath.gramsRange = 1...5000 inclusive. Hand-derived: 1.0 ∈ 1...5000 → gramsInRange returns 1.0. " +
                "Mutant: off-by-one treats 1 as invalid (exclusive lower bound)."
        )
    }

    func test_decode_gramsAtUpperBound_5000_decodesSuccessfully_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDict(grams: 5000.0))
        XCTAssertNoThrow(
            try RecipeShareCodec.decode(payload),
            "RecipeMath.gramsRange = 1...5000 inclusive. Hand-derived: 5000.0 ∈ 1...5000 → gramsInRange returns 5000.0. " +
                "Mutant: off-by-one uses < instead of <=, rejects 5000."
        )
    }

    func test_decode_gramsAboveUpperBound_5001_throwsInvalidValue_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDict(grams: 5001.0))
        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.gramsRange = 1...5000. Hand-derived: 5001 > 5000 → outside range → .invalidValue. " +
                               "Mutant: off-by-one allows 5001.")
        }
    }

    func test_decode_gramsAbsurdFiniteValue_throwsInvalidValue_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDict(grams: 1_000_000.0))
        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.gramsRange = 1...5000. Hand-derived: 1_000_000 is finite but >> 5000 → not in " +
                               "range → .invalidValue. Mutant: only isFinite checked, range check absent; huge grams accepted.")
        }
    }

    func test_decode_cookedWeightPresent_justAboveUpperBound_20001_throwsInvalidValue_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDictWithCookedWeight(20_001.0))
        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.cookedWeightRange = 1...20_000. Hand-derived: 20_001 > 20_000 → " +
                               "sanitizedCookedWeight range check fails → .invalidValue. " +
                               "Mutant: upper bound not checked for cooked weight, 20_001 accepted.")
        }
    }

    func test_decode_cookedWeightPresent_0point5_throwsInvalidValue_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDictWithCookedWeight(0.5))
        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.cookedWeightRange = 1...20_000. Hand-derived: 0.5 < 1 → outside range → " +
                               ".invalidValue. Mutant: lower bound check absent, sub-gram cooked weight accepted.")
        }
    }

    func test_decode_cookedWeightAtLowerBound_1_decodesSuccessfully_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDictWithCookedWeight(1.0))
        XCTAssertNoThrow(
            try RecipeShareCodec.decode(payload),
            "RecipeMath.cookedWeightRange = 1...20_000 inclusive. Hand-derived: 1.0 ∈ range → success. " +
                "Mutant: exclusive lower bound rejects 1."
        )
    }

    func test_decode_cookedWeightAtUpperBound_20000_decodesSuccessfully_expectedFromSpec() throws {
        let payload = try makeEnvelopePayload(makeDishDictWithCookedWeight(20_000.0))
        XCTAssertNoThrow(
            try RecipeShareCodec.decode(payload),
            "RecipeMath.cookedWeightRange = 1...20_000 inclusive. Hand-derived: 20_000 ∈ range → success. " +
                "Mutant: exclusive upper bound rejects 20_000."
        )
    }

    func test_decode_cookedWeightNil_fixedMode_decodesSuccessfully_expectedFromSpec() throws {
        let dishDict: [String: Any] = [
            "n": "dish",
            "ing": [[
                "n": "ingredient",
                "g": 100.0,
                "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
            ]],
            "raw": 100.0,
            "t": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "p": ["k": 100.0, "p": 5.0, "f": 2.0, "c": 10.0]
        ]
        let payload = try makeEnvelopePayload(dishDict)
        XCTAssertNoThrow(
            try RecipeShareCodec.decode(payload),
            "CLAUDE.md §7.7: nil cookedWeightG ≡ FIXED mode; RecipeShareCodec.sanitizedCookedWeight returns nil " +
                "immediately on nil input. Mutant: nil cooked weight treated as out-of-range and rejected."
        )
    }

    func test_decode_decompressedPayloadExceedsCeiling_throwsMalformed_expectedFromSpec() throws {
        let ceilingBytes = RecipeShareCodec.maxDecompressedBytes
        let oversizedBytes = ceilingBytes + 1

        let filler = Data(repeating: UInt8(ascii: "x"), count: oversizedBytes)
        let compressed = try (filler as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)

        XCTAssertThrowsError(try RecipeShareCodec.decode(payload)) { error in
            XCTAssertEqual(error as? RecipeShareError, .malformed,
                           "RecipeShareCodec.maxDecompressedBytes = 256 * 1024 = 262_144. " +
                               "Hand-derived: decompressed size = 262_145 > 262_144 → guard json.count <= " +
                               "maxDecompressedBytes fails → .malformed. " +
                               "Note: the ceiling is unreachable via the public encode path because the " +
                               "count+string field caps (15 dishes × 40 ingredients × max name/brand/emoji lengths) " +
                               "produce at most ~180 KB of JSON before compression; the ceiling only guards " +
                               "against hand-crafted hostile payloads. " +
                               "Mutant: ceiling check absent; a hostile 300 KB blob is decoded.")
        }
    }
}
