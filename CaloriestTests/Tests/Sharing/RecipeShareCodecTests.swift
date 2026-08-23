import XCTest
@testable import Caloriest

@MainActor
final class RecipeShareCodecTests: BaseTestCase {

    private func makeDish(
        name: String = "Test Dish",
        descriptionText: String? = nil,
        emoji: String? = nil,
        imageURL: String? = nil,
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
            descriptionText: descriptionText,
            emoji: emoji,
            imageURL: imageURL,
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
        emoji: String? = nil,
        imageURL: String? = nil,
        source: FoodSource? = nil
    ) -> DishIngredient {
        DishIngredient(
            ingredientId: nil,
            name: name,
            brand: brand,
            grams: grams,
            per100g: per100g,
            isLiquid: isLiquid,
            emoji: emoji,
            imageURL: imageURL,
            source: source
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

    func test_sanitizedIngredient_imageURL_alwaysNil_perImageSharingSpec() throws {
        let wireIngredient = RecipeShareIngredient(
            name: "Espresso",
            brand: nil,
            grams: 40,
            per100g: RecipeShareMacros(CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)),
            isLiquid: nil,
            emoji: "☕"
        )

        let sanitized = try RecipeShareCodec.sanitizedIngredient(from: wireIngredient)

        XCTAssertNil(
            sanitized.imageURL,
            "CLAUDE.md §7.8 image-sharing spec: 'sanitizedIngredient forces imageURL = nil in share payloads — " +
                "images are never shared.' RecipeShareCodec.sanitizedIngredient must hardcode imageURL: nil on the " +
                "produced DishIngredient regardless of any other field. " +
                "Mutant: a future field addition threading a URL through would leak retailer/private image links " +
                "into a share payload sent to another user."
        )
    }

    func test_codec_dishesFromEnvelope_ingredientImageURL_neverSurvivesRoundTrip_perImageSharingSpec() throws {
        let ingredient = makeIngredient(
            name: "Espresso",
            grams: 40,
            per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)
        )
        let dish = makeDish(name: "Raf Coffee", ingredients: [ingredient], rawWeightG: 40)
        let envelope = RecipeShareEnvelope(dishes: [dish])
        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let decodedIngredient = try XCTUnwrap(decoded.first?.ingredients.first)
        XCTAssertNil(
            decodedIngredient.imageURL,
            "CLAUDE.md §7.8 image-sharing spec: images are never shared — even though the source DishIngredient " +
                "(via a Dish embedded snapshot) could in principle carry an imageURL, the wire envelope " +
                "(RecipeShareIngredient) has no imageURL field at all, so a decoded share import can never " +
                "produce one. Mutant: a wire field added without updating sanitizedIngredient would leak it."
        )
    }

    func test_sanitizedIngredient_source_threadsThrough_expectedFromSpec() throws {
        let wireIngredient = RecipeShareIngredient(
            name: "Espresso",
            brand: nil,
            grams: 40,
            per100g: RecipeShareMacros(CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)),
            isLiquid: nil,
            emoji: "☕",
            source: .zakaz
        )

        let sanitized = try RecipeShareCodec.sanitizedIngredient(from: wireIngredient)

        XCTAssertEqual(
            sanitized.source,
            .zakaz,
            "docs/decisions/food-data-source.md rev 2.3: RecipeShareCodec.sanitizedIngredient must carry " +
                "wire.source verbatim into the produced DishIngredient. " +
                "Catches: the source being dropped or hardcoded during import sanitization."
        )
    }

    func test_sanitizedIngredient_nilSource_staysNil_expectedFromSpec() throws {
        let wireIngredient = RecipeShareIngredient(
            name: "Legacy Espresso",
            brand: nil,
            grams: 40,
            per100g: RecipeShareMacros(CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)),
            isLiquid: nil,
            emoji: nil
        )

        let sanitized = try RecipeShareCodec.sanitizedIngredient(from: wireIngredient)

        XCTAssertNil(
            sanitized.source,
            "docs/decisions/food-data-source.md rev 2.3: a wire ingredient carrying no source (legacy share " +
                "payload) must sanitize to a nil DishIngredient.source, never a fabricated default case."
        )
    }

    func test_recipeShareIngredient_initFromDishIngredient_threadsSource_expectedFromSpec() {
        let ingredient = makeIngredient(name: "Cream 20%", source: .silpo)

        let wire = RecipeShareIngredient(from: ingredient)

        XCTAssertEqual(
            wire.source,
            .silpo,
            "docs/decisions/food-data-source.md rev 2.3: RecipeShareIngredient(from:) must carry " +
                "DishIngredient.source through onto the wire envelope. Catches the outbound share path dropping " +
                "the source field."
        )
    }

    func test_recipeShareIngredient_encode_usesShortWireKey_s_expectedFromSpec() throws {
        let wireIngredient = RecipeShareIngredient(
            name: "Burger",
            brand: nil,
            grams: 250,
            per100g: RecipeShareMacros(CachedMacros(kcal: 225, p: 9.7, f: 14.4, c: 13.7)),
            isLiquid: nil,
            emoji: "🍔",
            source: .gemini
        )

        let data = try JSONEncoder().encode(wireIngredient)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(
            json["s"] as? String,
            "gemini",
            "docs/decisions/food-data-source.md rev 2.3: RecipeShareIngredient.source encodes under the short " +
                "wire key 's' (CodingKeys). Catches the CodingKey reverting to the long property name 'source' " +
                "or the raw value being wrong."
        )
    }

    func test_recipeShareIngredient_encodeDecode_roundTrip_preservesSource_expectedFromSpec() throws {
        let original = RecipeShareIngredient(
            name: "OFF Product",
            brand: nil,
            grams: 100,
            per100g: RecipeShareMacros(CachedMacros(kcal: 150, p: 6, f: 3, c: 20)),
            isLiquid: nil,
            emoji: nil,
            source: .off
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(RecipeShareIngredient.self, from: data)

        XCTAssertEqual(
            decoded.source,
            .off,
            "docs/decisions/food-data-source.md rev 2.3: the newly added '.off' case must survive an " +
                "encode→decode round trip through the wire envelope exactly like any other FoodSource case."
        )
    }

    func test_recipeShareIngredient_decode_legacyPayloadWithoutSKey_sourceDecodesNil_expectedFromSpec() throws {
        let legacyJSON = """
        {"n": "Legacy Ingredient", "g": 40, "p": {"k": 5, "p": 0.1, "f": 0, "c": 0.8}}
        """

        let decoded = try JSONDecoder().decode(RecipeShareIngredient.self, from: Data(legacyJSON.utf8))

        XCTAssertNil(
            decoded.source,
            "docs/decisions/food-data-source.md rev 2.3: 'old payloads without \"s\" decode nil' — a legacy share " +
                "payload predating source attribution must decode with source == nil, never throw and never " +
                "fabricate a default case for the missing key."
        )
    }

    func test_codec_dishesFromEnvelope_ingredientSource_survivesFullRoundTrip_expectedFromSpec() throws {
        let ingredient = makeIngredient(name: "Cream 20%", grams: 100, source: .silpo)
        let dish = makeDish(name: "Raf Coffee", ingredients: [ingredient], rawWeightG: 100)
        let envelope = RecipeShareEnvelope(dishes: [dish])

        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let decodedIngredient = try XCTUnwrap(decoded.first?.ingredients.first)
        XCTAssertEqual(
            decodedIngredient.source,
            .silpo,
            "docs/decisions/food-data-source.md rev 2.3: unlike imageURL (which is deliberately stripped for " +
                "sharing), source DOES survive the full Dish→RecipeShareEnvelope(dishes:)→RecipeShareCodec.dishes " +
                "round trip. Catches source being silently stripped alongside imageURL."
        )
    }

    func test_codec_maxRecipesConstant_matches15_expectedFromSpec() {
        XCTAssertEqual(
            RecipeShareCodec.maxRecipes, 15,
            "ADR recipe-sharing.md v2, CLAUDE.md §7.8: cap is ≤15 recipes. " +
                "Mutant: constant changed to 14 or 16 — boundary tests catch the behaviour but not the constant drift."
        )
    }

    func test_codec_maxIngredientsConstant_matches40_expectedFromSpec() {
        XCTAssertEqual(
            RecipeShareCodec.maxIngredientsPerDish, 40,
            "CLAUDE.md §7.8: cap on ingredients is ≤40/dish (mirrors RecipeMath.ingredientCountRange.upperBound). " +
                "Mutant: constant drifts."
        )
    }

    func test_codec_dishesFromEnvelope_envelopeFromDishes_roundTrip_preservesNameEmojiIngredients_expectedFromSpec() throws {
        let original = rafDish()
        let envelope = RecipeShareEnvelope(dishes: [original])
        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let dish = try XCTUnwrap(decoded.first, "ADR: envelope→dishes of one dish must yield one dish.")
        XCTAssertEqual(dish.name, "Raf Coffee",
                       "ADR: name must survive RecipeShareEnvelope(dishes:)→dishes(from:) round-trip. " +
                           "Mutant: name field uses wrong CodingKey 'm' instead of 'n'.")
        XCTAssertEqual(dish.emoji, "☕",
                       "ADR: emoji must survive round-trip. Mutant: emoji field dropped on encode.")
        XCTAssertEqual(dish.ingredients.count, 3,
                       "ADR: ingredient count must be preserved. Mutant: ingredients array truncated.")
        XCTAssertEqual(dish.isLiquid, true,
                       "ADR: isLiquid flag must survive round-trip. Mutant: isLiquid always decoded as nil.")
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

    func test_codec_dishesFromEnvelope_versionMismatch2_throwsUnsupportedVersion_expectedFromSpec() throws {
        let envelope = RecipeShareEnvelope(v: 2, d: [RecipeShareDish(from: makeDish())])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .unsupportedVersion(2),
                           "ADR v2: 'unknown version → typed error'. v=2 must throw .unsupportedVersion(2). " +
                               "Mutant: version check absent → v2 envelope decoded with wrong semantics, no error thrown.")
        }
    }

    func test_codec_dishesFromEnvelope_emptyDArray_throwsEmpty_expectedFromSpec() throws {
        let envelope = RecipeShareEnvelope(v: 1, d: [])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .empty,
                           "ADR: empty dish array in envelope → .empty. " +
                               "Mutant: empty guard absent → sanitizedDish never called, returns [].")
        }
    }

    func test_codec_dishesFromEnvelope_16Dishes_throwsTooManyRecipes_expectedFromSpec() throws {
        let dishes = (0..<16).map { i in makeDish(name: "Dish \(i)") }
        let envelope = RecipeShareEnvelope(dishes: dishes)

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .tooManyRecipes,
                           "ADR: cap is ≤15; 16 → .tooManyRecipes. Mutant: off-by-one accepts 16.")
        }
    }

    func test_codec_dishesFromEnvelope_15Dishes_succeeds_expectedFromSpec() throws {
        let dishes = (0..<15).map { i in makeDish(name: "Dish \(i)") }
        let envelope = RecipeShareEnvelope(dishes: dishes)

        XCTAssertNoThrow(
            try RecipeShareCodec.dishes(from: envelope),
            "ADR: exactly 15 dishes is within the cap. Mutant: cap treated as 14 rejects this."
        )
    }

    func test_codec_dishesFromEnvelope_bogusStoredTotals_recomputedByRecipeMath_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Bread",
            grams: 200,
            per100g: CachedMacros(kcal: 265, p: 9.0, f: 3.2, c: 49.0)
        )
        let dishWithBogusValues = makeDish(
            name: "Honest Bread",
            ingredients: [ingredient],
            rawWeightG: 200,
            cookedWeightG: nil,
            totals: CachedMacros.zero,
            per100g: CachedMacros.zero
        )
        let envelope = RecipeShareEnvelope(dishes: [dishWithBogusValues])
        let decoded = try RecipeShareCodec.dishes(from: envelope)
        let dish = try XCTUnwrap(decoded.first)

        let portion = RecipeIngredientPortion(grams: 200, per100g: ingredient.per100g)
        let expectedTotals = RecipeMath.totals(of: [portion])
        let expectedPer100g = RecipeMath.per100g(
            totals: expectedTotals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: 200, cookedWeightG: nil)
        )

        XCTAssertEqual(dish.totals.kcal, expectedTotals.kcal, accuracy: 0.01,
                       "ADR: import recomputes totals via RecipeMath — sender totals are never trusted. " +
                           "Hand-derived: 200 g bread @265 kcal/100g = 530 kcal; sender stored 0; must be 530. " +
                           "Mutant: decode copies sender's bogus totals directly → 0 kcal dish accepted.")
        XCTAssertEqual(dish.totals.p, expectedTotals.p, accuracy: 0.01,
                       "Hand-derived: protein = 200 × 0.09 = 18 g. Bogus stored = 0. Must be 18 after decode.")
        XCTAssertEqual(dish.totals.f, expectedTotals.f, accuracy: 0.01,
                       "Hand-derived: fat = 200 × 0.032 = 6.4 g. Must be 6.4 after decode.")
        XCTAssertEqual(dish.totals.c, expectedTotals.c, accuracy: 0.01,
                       "Hand-derived: carbs = 200 × 0.49 = 98 g. Must be 98 after decode.")
        XCTAssertEqual(dish.per100g.kcal, expectedPer100g.kcal, accuracy: 0.01,
                       "Hand-derived: per100g.kcal = 530 × 100 / 200 = 265 kcal. Bogus stored = 0. " +
                           "Must be 265 after decode. Mutant: decode copies sender's bogus per100g.")
    }

    func test_codec_dishesFromEnvelope_doubledBogusKcal_recomputedToCorrectValue_expectedFromSpec() throws {
        let ingredient = makeIngredient(
            name: "Oats",
            grams: 100,
            per100g: CachedMacros(kcal: 389, p: 16.9, f: 6.9, c: 66.3)
        )
        let dishWithDoubled = makeDish(
            name: "Oatmeal",
            ingredients: [ingredient],
            rawWeightG: 100,
            totals: CachedMacros(kcal: 778, p: 33.8, f: 13.8, c: 132.6),
            per100g: CachedMacros(kcal: 778, p: 33.8, f: 13.8, c: 132.6)
        )
        let envelope = RecipeShareEnvelope(dishes: [dishWithDoubled])
        let decoded = try RecipeShareCodec.dishes(from: envelope)
        let dish = try XCTUnwrap(decoded.first)

        let expectedKcal: Double = 389
        XCTAssertEqual(dish.totals.kcal, expectedKcal, accuracy: 0.01,
                       "ADR honest-numbers: sender doubled the kcal (778 instead of 389). " +
                           "Hand-derived: 100 g oats @389 kcal/100g = 389 kcal total. " +
                           "Decode MUST recompute from ingredients, discarding the doubled value. " +
                           "Mutant: decode copies the sender's inflated totals directly → 778 kcal.")
    }

    func test_codec_dishesFromEnvelope_negativeKcal_throwsInvalidValue_expectedFromSpec() throws {
        let wireIngredient = RecipeShareIngredient(
            from: makeIngredient(
                name: "bad macros",
                grams: 100,
                per100g: CachedMacros(kcal: 100, p: 5, f: 2, c: 10)
            )
        )
        let badMacros = RecipeShareMacros(CachedMacros(kcal: -50, p: 5, f: 2, c: 10))
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: wireIngredient.name,
                brand: nil,
                grams: wireIngredient.grams,
                per100g: badMacros,
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: 100,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR: reject NaN/negative macros (RecipeShareCodec.finiteNonNegative). " +
                               "Mutant: negative kcal passes; RecipeMath totals produce negative result.")
        }
    }

    func test_codec_dishesFromEnvelope_zeroGrams_throwsInvalidValue_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "zero-gram ingredient",
                brand: nil,
                grams: 0.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: 0.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR: grams must be > 0 (RecipeShareCodec.gramsInRange: value > 0). 0.0 grams → .invalidValue. " +
                               "Mutant: zero-gram ingredient silently accepted.")
        }
    }

    func test_codec_dishesFromEnvelope_negativeGrams_throwsInvalidValue_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "negative ingredient",
                brand: nil,
                grams: -50.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: -50.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR: negative grams rejected (RecipeShareCodec.gramsInRange). " +
                               "Mutant: negative grams accepted; RecipeMath totals undercount.")
        }
    }

    func test_codec_dishesFromEnvelope_emptyDishName_throwsInvalidValue_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "   ",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "ingredient",
                brand: nil,
                grams: 100.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: 100.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "ADR: whitespace-only name trims to empty → .invalidValue " +
                               "(RecipeShareCodec.clampedName + guard !name.isEmpty). " +
                               "Mutant: empty names accepted; UI displays nameless recipes.")
        }
    }

    func test_codec_dishesFromEnvelope_cookedWeightPresentAboveRange_throwsInvalidValue_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "ingredient",
                brand: nil,
                grams: 100.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: 100.0,
            cookedWeightG: 20_001.0,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertThrowsError(try RecipeShareCodec.dishes(from: envelope)) { error in
            XCTAssertEqual(error as? RecipeShareError, .invalidValue,
                           "RecipeMath.cookedWeightRange = 1...20_000. Hand-derived: 20_001 > 20_000 → .invalidValue. " +
                               "Mutant: upper bound not checked for cooked weight, 20_001 accepted.")
        }
    }

    func test_codec_dishesFromEnvelope_cookedWeightAtUpperBound20000_succeeds_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "ingredient",
                brand: nil,
                grams: 100.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
                isLiquid: nil,
                emoji: nil
            )],
            rawWeightG: 100.0,
            cookedWeightG: 20_000.0,
            totals: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 100, p: 5, f: 2, c: 10)),
            isLiquid: nil
        )
        let envelope = RecipeShareEnvelope(v: 1, d: [wireDish])

        XCTAssertNoThrow(
            try RecipeShareCodec.dishes(from: envelope),
            "RecipeMath.cookedWeightRange = 1...20_000 inclusive. Hand-derived: 20_000 ∈ range → success. " +
                "Mutant: exclusive upper bound rejects 20_000."
        )
    }

    func test_codec_dishesFromEnvelope_ingredientBrand_preserved_expectedFromSpec() throws {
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
        let envelope = RecipeShareEnvelope(dishes: [dish])
        let decoded = try RecipeShareCodec.dishes(from: envelope)
        let decodedIngredient = try XCTUnwrap(decoded.first?.ingredients.first)

        XCTAssertEqual(decodedIngredient.brand, "Corona",
                       "ADR: DishIngredient.brand must survive envelope round-trip (RecipeShareIngredient CodingKey 'b'). " +
                           "Mutant: brand field dropped or mapped to wrong key → nil on decode.")
    }

    func test_codec_dishesFromEnvelope_cookedWeightSet_vs_nil_expectedFromSpec() throws {
        let ingredientA = makeIngredient(
            name: "Pasta",
            grams: 200,
            per100g: CachedMacros(kcal: 357, p: 12.5, f: 1.5, c: 72.0)
        )
        let cookedWeight: Double = 280
        let portions = [RecipeIngredientPortion(grams: 200, per100g: ingredientA.per100g)]
        let totals = RecipeMath.totals(of: portions)
        let rawWeight = RecipeMath.rawWeight(of: portions)
        let per100g = RecipeMath.per100g(
            totals: totals,
            effectiveWeight: RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cookedWeight)
        )
        let dishWithCooked = makeDish(
            name: "Pasta Rescaled",
            ingredients: [ingredientA],
            rawWeightG: rawWeight,
            cookedWeightG: cookedWeight,
            totals: totals,
            per100g: per100g
        )
        let dishWithoutCooked = makeDish(
            name: "Plain Pasta",
            ingredients: [ingredientA],
            rawWeightG: rawWeight,
            totals: totals,
            per100g: RecipeMath.per100g(
                totals: totals,
                effectiveWeight: rawWeight
            )
        )
        let envelope = RecipeShareEnvelope(dishes: [dishWithCooked, dishWithoutCooked])
        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let decodedCookedWeight = try XCTUnwrap(
            decoded[0].cookedWeightG,
            "ADR: cookedWeightG must survive round-trip. Mutant: optional Double always decoded as nil."
        )
        XCTAssertEqual(decodedCookedWeight, cookedWeight, accuracy: 0.001,
                       "ADR: cookedWeightG value must equal the original 280 g.")
        XCTAssertNil(decoded[1].cookedWeightG,
                     "ADR: nil cookedWeightG (FIXED recipe) must remain nil. " +
                         "Mutant: nil serialised as 0 and decoded as non-nil 0.")
    }

    func test_codec_dishesFromEnvelope_rawWeightRecomputedFromIngredients_expectedFromSpec() throws {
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
        let envelope = RecipeShareEnvelope(dishes: [dish])
        let decoded = try RecipeShareCodec.dishes(from: envelope)
        let decodedDish = try XCTUnwrap(decoded.first)

        XCTAssertEqual(decodedDish.rawWeightG, 500, accuracy: 0.001,
                       "ADR: rawWeightG is recomputed from Σ ingredient grams during decode. " +
                           "Hand-derived: Σ grams = 500. Mutant: rawWeightG taken from wire value, not recomputed.")
        let decodedCooked = try XCTUnwrap(
            decodedDish.cookedWeightG,
            "ADR: cookedWeightG must survive for RESCALED mode."
        )
        XCTAssertEqual(decodedCooked, cookedWeightG, accuracy: 0.001,
                       "ADR: cookedWeightG value must equal the original 380 g.")
        XCTAssertEqual(decodedDish.per100g.kcal, per100g.kcal, accuracy: 0.01,
                       "ADR honest-numbers: per100g.kcal recomputed from RecipeMath. " +
                           "Hand-derived: totals.kcal = 500 × 1.65 = 825; effectiveWeight = 380; per100g = 825×100/380 ≈ 217.1")
    }

    // MARK: - descriptionText + imageURL (recipe description + photo feature)

    func test_clampedDescription_nil_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            RecipeShareCodec.clampedDescription(nil),
            "A nil description must sanitize to nil, never an empty string."
        )
    }

    func test_clampedDescription_emptyString_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            RecipeShareCodec.clampedDescription(""),
            "RecipeMath.descriptionLengthRange floor is 0, but the trimmed/empty→nil convention (mirroring " +
                "clampedBrand/clampedEmoji) means an empty string is stored as nil, not an empty string key."
        )
    }

    func test_clampedDescription_whitespaceOnly_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            RecipeShareCodec.clampedDescription("   \n\t  "),
            "Task spec explicit check: 'whitespace-only → nil' — a description of only spaces/tabs/newlines must " +
                "trim to empty and sanitize to nil. Mutant: whitespace preserved as a 'blank but present' description."
        )
    }

    func test_clampedDescription_leadingTrailingWhitespace_trims_expectedFromSpec() {
        XCTAssertEqual(
            RecipeShareCodec.clampedDescription("  A cozy espresso.  "),
            "A cozy espresso.",
            "Surrounding whitespace must be trimmed before storage, mirroring clampedName/clampedBrand."
        )
    }

    func test_clampedDescription_exactly2000Chars_returnsUnchanged_expectedFromSpec() {
        let exactly2000 = String(repeating: "a", count: 2000)
        XCTAssertEqual(
            RecipeShareCodec.clampedDescription(exactly2000),
            exactly2000,
            "RecipeMath.descriptionLengthRange = 0...2000 — 2000 is the inclusive ceiling and must pass unchanged. " +
                "Mutant: an off-by-one cap at 1999 truncates the boundary value."
        )
    }

    func test_clampedDescription_2001Chars_truncatesTo2000_expectedFromSpec() {
        let tooLong = String(repeating: "b", count: 2001)
        let result = RecipeShareCodec.clampedDescription(tooLong)
        XCTAssertEqual(
            result?.count, 2000,
            "Task spec: 'caps at 2000 characters' — one character over the ceiling must be truncated to exactly 2000."
        )
        XCTAssertEqual(
            result, String(repeating: "b", count: 2000),
            "The clamp must keep the FIRST 2000 characters (a prefix), not truncate from the front or middle."
        )
    }

    func test_sanitizedDish_descriptionText_threadsThroughClampedDescription_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            descriptionText: "  A rich borscht with beets and sour cream.  ",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "Beet", brand: nil, grams: 200.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
                isLiquid: nil, emoji: nil
            )],
            rawWeightG: 200.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 86, p: 3.2, f: 0.4, c: 19.2)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
            isLiquid: nil
        )

        let dish = try RecipeShareCodec.sanitizedDish(from: wireDish)

        XCTAssertEqual(
            dish.descriptionText, "A rich borscht with beets and sour cream.",
            "sanitizedDish(from:) must run wire.descriptionText through clampedDescription (trim + cap), " +
                "mirroring how name/brand/emoji are sanitized."
        )
    }

    func test_sanitizedDish_descriptionTextAbsent_decodesNil_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            ingredients: [RecipeShareIngredient(
                name: "Beet", brand: nil, grams: 200.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
                isLiquid: nil, emoji: nil
            )],
            rawWeightG: 200.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 86, p: 3.2, f: 0.4, c: 19.2)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
            isLiquid: nil
        )

        let dish = try RecipeShareCodec.sanitizedDish(from: wireDish)

        XCTAssertNil(
            dish.descriptionText,
            "Task spec: 'old payloads without ds/img decode with nils' — a wire dish built without descriptionText " +
                "(RecipeShareDish's default = nil) must sanitize to nil, never a fabricated empty string."
        )
    }

    func test_sanitizedDish_imageURL_validRecipeImageURL_survivesSanitization_expectedFromSpec() throws {
        let validURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            imageURL: validURL,
            ingredients: [RecipeShareIngredient(
                name: "Beet", brand: nil, grams: 200.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
                isLiquid: nil, emoji: nil
            )],
            rawWeightG: 200.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 86, p: 3.2, f: 0.4, c: 19.2)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
            isLiquid: nil
        )

        let dish = try RecipeShareCodec.sanitizedDish(from: wireDish)

        XCTAssertEqual(
            dish.imageURL, validURL,
            "Task spec: sanitizedDish(from:) must run wire.imageURL through RecipeImageURL.sanitized — a valid " +
                "canonical recipe-image URL must survive."
        )
    }

    func test_sanitizedDish_imageURL_hostileForeignHost_becomesNilOnDecode_securitySpec() throws {
        let hostileURL = "https://evil.example.com/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        let wireDish = RecipeShareDish(
            name: "dish",
            emoji: nil,
            imageURL: hostileURL,
            ingredients: [RecipeShareIngredient(
                name: "Beet", brand: nil, grams: 200.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
                isLiquid: nil, emoji: nil
            )],
            rawWeightG: 200.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 86, p: 3.2, f: 0.4, c: 19.2)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
            isLiquid: nil
        )

        let dish = try RecipeShareCodec.sanitizedDish(from: wireDish)

        XCTAssertNil(
            dish.imageURL,
            "Task spec: 'Hostile img values (foreign host etc.) become nil on decode' — a foreign-host URL smuggled " +
                "into an incoming share payload must never survive into the imported Dish. " +
                "Mutant: wire.imageURL is copied verbatim without running through RecipeImageURL.sanitized."
        )
    }

    func test_recipeShareDish_initFromDish_hostileForeignHostImageURL_becomesNilOnEncode_securitySpec() {
        let hostileURL = "https://evil.example.com/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        let dish = makeDish(name: "Corrupted Local Dish", imageURL: hostileURL)

        let wire = RecipeShareDish(from: dish)

        XCTAssertNil(
            wire.imageURL,
            "Task spec: 'Hostile img values become nil ... on encode (encode-side clamp also applied)' — even if a " +
                "local Dish somehow carries a foreign-host imageURL, RecipeShareDish(from:) must sanitize it away " +
                "before it ever reaches the outgoing share payload. Mutant: RecipeShareDish.init(from:) copies " +
                "dish.imageURL verbatim instead of running RecipeImageURL.sanitized."
        )
    }

    func test_recipeShareDish_initFromDish_validImageURL_survivesEncode_expectedFromSpec() {
        let validURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        let dish = makeDish(name: "Raf Coffee", imageURL: validURL)

        let wire = RecipeShareDish(from: dish)

        XCTAssertEqual(wire.imageURL, validURL, "A valid recipe-image imageURL must survive the outbound encode.")
    }

    func test_recipeShareDish_decode_legacyPayloadWithoutDsOrImgKeys_bothDecodeNil_expectedFromSpec() throws {
        let legacyJSON = """
        {"n":"Legacy Dish","e":null,"ing":[{"n":"Beet","g":200,"p":{"k":43,"p":1.6,"f":0.2,"c":9.6}}], \
        "raw":200,"ck":null,"t":{"k":86,"p":3.2,"f":0.4,"c":19.2},"p":{"k":43,"p":1.6,"f":0.2,"c":9.6},"l":null}
        """
        let decoded = try JSONDecoder().decode(RecipeShareDish.self, from: Data(legacyJSON.utf8))

        XCTAssertNil(
            decoded.descriptionText,
            "Task spec: 'old payloads without ds/img decode with nils' — a legacy wire payload predating this " +
                "feature has no 'ds' key and must decode nil, never throw a missing-key error."
        )
        XCTAssertNil(
            decoded.imageURL,
            "Task spec: a legacy wire payload with no 'img' key must decode nil."
        )
        XCTAssertEqual(decoded.name, "Legacy Dish", "Sibling fields must still decode from the legacy payload.")
    }

    func test_recipeShareDish_encode_usesShortWireKeysDsAndImg_expectedFromSpec() throws {
        let wireDish = RecipeShareDish(
            name: "dish",
            descriptionText: "A short description.",
            emoji: nil,
            imageURL: "https://caloriest-api.comeodore.services/v1/recipe-image/abc123",
            ingredients: [RecipeShareIngredient(
                name: "Beet", brand: nil, grams: 200.0,
                per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
                isLiquid: nil, emoji: nil
            )],
            rawWeightG: 200.0,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros(kcal: 86, p: 3.2, f: 0.4, c: 19.2)),
            per100g: RecipeShareMacros(CachedMacros(kcal: 43, p: 1.6, f: 0.2, c: 9.6)),
            isLiquid: nil
        )

        let data = try JSONEncoder().encode(wireDish)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(
            json["ds"] as? String, "A short description.",
            "RecipeShareEnvelope.swift CodingKeys: descriptionText encodes under the short wire key 'ds'. " +
                "Mutant: reverts to the long property name 'descriptionText', bloating the share payload."
        )
        XCTAssertEqual(
            json["img"] as? String, "https://caloriest-api.comeodore.services/v1/recipe-image/abc123",
            "RecipeShareEnvelope.swift CodingKeys: imageURL encodes under the short wire key 'img'."
        )
        XCTAssertNil(json["descriptionText"], "The long property name must never appear alongside the short key.")
        XCTAssertNil(json["imageURL"], "The long property name must never appear alongside the short key.")
    }

    func test_codec_dishesFromEnvelope_descriptionTextAndImageURL_surviveFullRoundTrip_expectedFromSpec() throws {
        let validURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"
        let dish = makeDish(
            name: "Raf Coffee",
            descriptionText: "A cozy espresso with steamed cream.",
            imageURL: validURL,
            ingredients: [makeIngredient(name: "Espresso", grams: 40, per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8))],
            rawWeightG: 40
        )
        let envelope = RecipeShareEnvelope(dishes: [dish])

        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let result = try XCTUnwrap(decoded.first)
        XCTAssertEqual(
            result.descriptionText, "A cozy espresso with steamed cream.",
            "descriptionText must survive the full Dish→RecipeShareEnvelope(dishes:)→RecipeShareCodec.dishes round trip."
        )
        XCTAssertEqual(
            result.imageURL, validURL,
            "A valid imageURL must survive the full round trip end to end."
        )
    }

    func test_codec_dishesFromEnvelope_noDescriptionOrImage_bothDecodeNil_expectedFromSpec() throws {
        let dish = makeDish(name: "Plain Dish")
        let envelope = RecipeShareEnvelope(dishes: [dish])

        let decoded = try RecipeShareCodec.dishes(from: envelope)

        let result = try XCTUnwrap(decoded.first)
        XCTAssertNil(result.descriptionText, "A dish with no description must decode nil end to end, not ''.")
        XCTAssertNil(result.imageURL, "A dish with no photo must decode nil end to end.")
    }

    func test_codec_dishesFromEnvelope_cyrillicName_utf8Fidelity_expectedFromSpec() throws {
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
        let envelope = RecipeShareEnvelope(dishes: [dish])
        let decoded = try RecipeShareCodec.dishes(from: envelope)
        let result = try XCTUnwrap(decoded.first)

        XCTAssertEqual(result.name, cyrillicName,
                       "ADR: Cyrillic UTF-8 names must survive the envelope round-trip without corruption. " +
                           "Mutant: non-ASCII stripped by wrong string handling.")
        XCTAssertEqual(result.ingredients[0].name, "Волоські горіхи",
                       "ADR: ingredient Cyrillic name must also survive.")
        XCTAssertEqual(result.ingredients[0].brand, "Україна",
                       "ADR: Cyrillic brand must survive.")
    }
}
