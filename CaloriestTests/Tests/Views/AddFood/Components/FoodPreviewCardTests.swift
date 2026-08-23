import XCTest
@testable import Caloriest

@MainActor
final class FoodPreviewCardTests: BaseTestCase {

    func test_hitMacros_allThreeMacrosPresent_returnsCachedMacrosMatchingHitValues() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 38.0,
            protein100: 3.2,
            fat100: 1.0,
            carbs100: 4.7
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns a non-nil CachedMacros when ALL THREE of " +
                "protein100/fat100/carbs100 are non-nil."
        )
        XCTAssertEqual(macros.kcal, 38.0, accuracy: 0.001,
                       "Task spec §2: CachedMacros.kcal must come from hit.kcal100 when present. " +
                           "Catches: kcal hardcoded to 0 or dropped even though kcal100 is present.")
        XCTAssertEqual(macros.p, 3.2, accuracy: 0.001,
                       "Task spec §2: CachedMacros.p must equal hit.protein100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.f, 1.0, accuracy: 0.001,
                       "Task spec §2: CachedMacros.f must equal hit.fat100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.c, 4.7, accuracy: 0.001,
                       "Task spec §2: CachedMacros.c must equal hit.carbs100. Catches: p/f/c fields swapped.")
    }

    func test_hitMacros_proteinNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: nil,
            fat100: 8,
            carbs100: 35
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when ANY of the three macros is nil (honest numbers) — " +
                "protein100 nil here even though fat100/carbs100 are present. " +
                "Catches: a mutant that fabricates protein 0 via '?? 0' instead of refusing to build CachedMacros."
        )
    }

    func test_hitMacros_fatNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: 10,
            fat100: nil,
            carbs100: 35
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when fat100 is nil, even though protein100/carbs100 are present. " +
                "Catches: a mutant that only guards protein100/carbs100 and lets a nil fat100 fabricate a zero."
        )
    }

    func test_hitMacros_carbsNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: 10,
            fat100: 8,
            carbs100: nil
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when carbs100 is nil, even though protein100/fat100 are present. " +
                "Catches: a mutant that only guards protein100/fat100 and lets a nil carbs100 fabricate a zero."
        )
    }

    func test_hitMacros_allThreeNil_oldShapeHit_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 100,
            protein100: nil,
            fat100: nil,
            carbs100: nil
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §1+§2: an old-shape /v1/search hit (no macro keys, all three nil) must yield a nil " +
                "CachedMacros so the preview card hides the macros row entirely rather than rendering fabricated " +
                "zeros — backward compatibility at the UI-mapping layer, not just the decode layer."
        )
    }

    func test_hitMacros_kcal100Nil_allMacrosPresent_returnsCachedMacrosWithKcalZero() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: nil,
            protein100: 5.0,
            fat100: 2.0,
            carbs100: 20.0
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros only requires protein100/fat100/carbs100 to be non-nil — a nil kcal100 must " +
                "NOT prevent CachedMacros from being built (kcal is displayed separately from the hit)."
        )
        XCTAssertEqual(
            macros.kcal, 0, accuracy: 0.001,
            "Task spec §2: 'kcal100 nil with all three macros present → CachedMacros with kcal 0' — the row only " +
                "shows P/F/C. Catches: force-unwrapping kcal100 (crash) or leaving a stale/default non-zero kcal."
        )
        XCTAssertEqual(macros.p, 5.0, accuracy: 0.001)
        XCTAssertEqual(macros.f, 2.0, accuracy: 0.001)
        XCTAssertEqual(macros.c, 20.0, accuracy: 0.001)
    }

    func test_hitMacros_zeroValueMacros_sodaExample_returnsNonNilWithExactZeros() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 39,
            protein100: 0,
            fat100: 0,
            carbs100: 9.6
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: 'Zero values are legitimate (e.g. soda: p 0, f 0, c 9.6) → non-nil CachedMacros with " +
                "those exact values.' A present-but-zero macro is NOT the same as an absent (nil) macro. " +
                "Catches: a truthiness check (e.g. 'guard let p = hit.protein100, p > 0') that mistakes a real " +
                "zero for missing data and wrongly returns nil."
        )
        XCTAssertEqual(macros.p, 0, accuracy: 0.001,
                       "Task spec §2: protein 0 must decode through as an honest zero, not trigger the nil branch.")
        XCTAssertEqual(macros.f, 0, accuracy: 0.001,
                       "Task spec §2: fat 0 must decode through as an honest zero, not trigger the nil branch.")
        XCTAssertEqual(macros.c, 9.6, accuracy: 0.001,
                       "Task spec §2: carbs 9.6 must pass through unchanged alongside the two legitimate zeros.")
    }

    func test_entryMacros_grams200_scalesCachedMacrosToPer100() throws {
        let entry = DiaryEntry.makeMock(
            grams: 200,
            cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30)
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.entryMacros(entry),
            "Task spec §1: entryMacros must return non-nil for a positive grams value."
        )
        XCTAssertEqual(macros.kcal, 150, accuracy: 0.001,
                       "Task spec §1: cachedMacros × (100 / grams) — 300 kcal logged at 200 g scales to 150 " +
                           "kcal per 100 g. Catches: using grams directly as the factor instead of 100 / " +
                           "grams, or leaving kcal unscaled.")
        XCTAssertEqual(macros.p, 10, accuracy: 0.001,
                       "Task spec §1: 20 g protein at 200 g scales to 10 g per 100 g. Catches: scaling only " +
                           "kcal and leaving p/f/c at their logged (200 g) values.")
        XCTAssertEqual(macros.f, 5, accuracy: 0.001,
                       "Task spec §1: 10 g fat at 200 g scales to 5 g per 100 g. Catches: p/f/c fields " +
                           "swapped during scaling.")
        XCTAssertEqual(macros.c, 15, accuracy: 0.001,
                       "Task spec §1: 30 g carbs at 200 g scales to 15 g per 100 g. Catches: p/f/c fields " +
                           "swapped during scaling.")
    }

    func test_entryMacros_grams100_identity_returnsCachedMacrosUnchanged() throws {
        let cachedMacros = CachedMacros(kcal: 250, p: 12.5, f: 8, c: 30)
        let entry = DiaryEntry.makeMock(grams: 100, cachedMacros: cachedMacros)
        let macros = try XCTUnwrap(
            FoodPreviewCard.entryMacros(entry),
            "Task spec §1: entryMacros must return non-nil at the grams == 100 identity point."
        )
        XCTAssertEqual(macros.kcal, cachedMacros.kcal, accuracy: 0.001,
                       "Task spec §1: at grams == 100 the scale factor is 100/100 == 1 — kcal passes through " +
                           "unchanged. Catches: an off-by-one factor such as 100 / (grams + 1).")
        XCTAssertEqual(macros.p, cachedMacros.p, accuracy: 0.001,
                       "Task spec §1: identity at grams == 100 must hold for protein too.")
        XCTAssertEqual(macros.f, cachedMacros.f, accuracy: 0.001,
                       "Task spec §1: identity at grams == 100 must hold for fat too.")
        XCTAssertEqual(macros.c, cachedMacros.c, accuracy: 0.001,
                       "Task spec §1: identity at grams == 100 must hold for carbs too.")
    }

    func test_entryMacros_grams500mlKcal2695_returnsPer100Kcal539LiveFixture() throws {
        let entry = DiaryEntry.makeMock(
            grams: 500,
            cachedMacros: CachedMacros(kcal: 2695, p: 100, f: 150, c: 300),
            isLiquid: true
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.entryMacros(entry),
            "Task spec §1: live-pass fixture — a 500 ml logged entry must still scale to per-100 macros."
        )
        XCTAssertEqual(macros.kcal, 539, accuracy: 0.001,
                       "Task spec §1: real fixture from the live pass — 2695 kcal logged at 500 ml scales to " +
                           "539 kcal per 100 ml. Catches: a rounding-direction bug or a stale/hardcoded factor.")
        XCTAssertEqual(macros.p, 20, accuracy: 0.001,
                       "Task spec §1: 100 g protein at 500 ml scales to 20 g per 100 ml.")
        XCTAssertEqual(macros.f, 30, accuracy: 0.001,
                       "Task spec §1: 150 g fat at 500 ml scales to 30 g per 100 ml.")
        XCTAssertEqual(macros.c, 60, accuracy: 0.001,
                       "Task spec §1: 300 g carbs at 500 ml scales to 60 g per 100 ml.")
    }

    func test_entryMacros_gramsZero_returnsNilHonestNumbersGuard() {
        let entry = DiaryEntry.makeMock(grams: 0, cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30))
        XCTAssertNil(
            FoodPreviewCard.entryMacros(entry),
            "Task spec §1: honest-numbers guard — grams == 0 must return nil, never a fabricated (or " +
                "divide-by-zero) macro value. Catches: a mutant that flips 'grams > 0' to 'grams >= 0'."
        )
    }

    func test_entryMacros_gramsNegative_returnsNilHonestNumbersGuard() {
        let entry = DiaryEntry.makeMock(grams: -50, cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30))
        XCTAssertNil(
            FoodPreviewCard.entryMacros(entry),
            "Task spec §1: honest-numbers guard — a negative grams value (data corruption) must return nil, " +
                "not a sign-flipped or fabricated macro. Catches: a guard that only checks 'grams == 0' and " +
                "lets negative grams fall through to scaled(by:)."
        )
    }

    func test_initEntryResolvedFoodNil_missingName_defaultsToUntitledFood() {
        let entry = DiaryEntry.makeMock(grams: 200, name: nil)
        let card = FoodPreviewCard(entry: entry)
        XCTAssertEqual(
            card.name, "Untitled food",
            "Task spec §2: entry.name == nil must default to the literal 'Untitled food'. Catches: leaving " +
                "name nil (crash on the non-optional stored property) or defaulting to a different placeholder."
        )
    }

    func test_initEntryResolvedFoodNil_populatesIdentityAndDerivedMacrosFromEntry() throws {
        let entry = DiaryEntry.makeMock(
            grams: 200,
            cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30),
            name: "Chicken Salad",
            brand: "ChefsTable",
            isLiquid: true,
            emoji: "🥗",
            imageURL: "https://example.com/img.jpg"
        )
        let card = FoodPreviewCard(entry: entry)
        XCTAssertEqual(card.name, "Chicken Salad",
                       "Task spec §2: with resolvedFood nil, name comes straight from entry.name.")
        XCTAssertEqual(card.brand, "ChefsTable",
                       "Task spec §2: brand comes from entry.brand. Catches: brand dropped or read from the " +
                           "wrong source.")
        XCTAssertEqual(card.emoji, "🥗",
                       "Task spec §2: emoji comes from entry.emoji.")
        XCTAssertEqual(card.imageURL, "https://example.com/img.jpg",
                       "Task spec §2: imageURL comes from entry.imageURL.")
        XCTAssertTrue(card.isLiquid,
                      "Task spec §2: isLiquid == entry.isLiquid ?? false — entry.isLiquid is true here. " +
                          "Catches: isLiquid hardcoded to false regardless of the entry.")
        let macros = try XCTUnwrap(
            card.macros,
            "Task spec §2: macros == entryMacros(entry) when resolvedFood is nil, and entry.grams > 0 here."
        )
        XCTAssertEqual(macros.kcal, 150, accuracy: 0.001,
                       "Task spec §2: derived per-100 kcal from the 200 g / 300 kcal logged entry.")
        XCTAssertEqual(macros.p, 10, accuracy: 0.001,
                       "Task spec §2: derived per-100 protein from the 200 g / 20 g logged entry.")
        XCTAssertEqual(macros.f, 5, accuracy: 0.001,
                       "Task spec §2: derived per-100 fat from the 200 g / 10 g logged entry.")
        XCTAssertEqual(macros.c, 15, accuracy: 0.001,
                       "Task spec §2: derived per-100 carbs from the 200 g / 30 g logged entry.")
        let kcal = try XCTUnwrap(
            card.kcal,
            "Task spec §2: kcal == the derived per100g.kcal, not nil, when entryMacros succeeds."
        )
        XCTAssertEqual(kcal, 150, accuracy: 0.001,
                       "Task spec §2: card.kcal must mirror macros.kcal exactly. Catches: kcal read from a " +
                           "stale/unscaled source.")
        XCTAssertNil(card.portionGrams,
                     "Task spec §2: portionGrams == resolvedFood?.defaultServingG — nil when resolvedFood is " +
                         "nil. Catches: falling back to some other prefill value instead of nil.")
    }

    func test_initEntryResolvedFoodNil_isLiquidNil_defaultsToFalse() {
        let entry = DiaryEntry.makeMock(grams: 100, isLiquid: nil)
        let card = FoodPreviewCard(entry: entry)
        XCTAssertFalse(
            card.isLiquid,
            "Task spec §2: entry.isLiquid == nil must default to false via '?? false'. Catches: force-unwrap " +
                "crash or defaulting to true."
        )
    }

    func test_initEntryResolvedFoodNil_gramsZero_macrosAndKcalStayNil() {
        let entry = DiaryEntry.makeMock(grams: 0, cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30))
        let card = FoodPreviewCard(entry: entry)
        XCTAssertNil(
            card.macros,
            "Task spec §2 honest-numbers guard: grams == 0 propagates through init as a nil macros, never a " +
                "fabricated 0/Infinity value."
        )
        XCTAssertNil(
            card.kcal,
            "Task spec §2 honest-numbers guard: kcal must be nil (never 0) when the derivation is impossible, " +
                "so the UI renders '—' rather than a fabricated zero (CLAUDE.md standing rule 4)."
        )
    }

    func test_initEntryResolvedFoodSet_macrosStayFrozenEntryDerived_portionComesFromFood() throws {
        let entry = DiaryEntry.makeMock(
            grams: 200,
            cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30),
            name: "Old Snack Name",
            brand: "OldBrand",
            isLiquid: true,
            emoji: "🍫",
            imageURL: "https://cdn.example.com/old.jpg"
        )
        let food = Food.makeMock(
            name: "New Snack Name",
            brand: "NewBrand",
            per100g: CachedMacros(kcal: 400, p: 25, f: 15, c: 45),
            defaultServingG: 45,
            isLiquid: false,
            emoji: "🍭",
            imageURL: "https://cdn.example.com/new.jpg"
        )
        let card = FoodPreviewCard(entry: entry, resolvedFood: food)
        let macros = try XCTUnwrap(
            card.macros,
            "cachedMacros freeze at write: the card derives per-100 from the entry even when the Food resolves."
        )
        XCTAssertEqual(macros.kcal, 150, accuracy: 0.001,
                       "Frozen-macros invariant: per-100 kcal must stay the entry-derived 150 (300 kcal / 200 g), " +
                           "never the live food.per100g (400). Catches: enrichment overriding frozen macros.")
        XCTAssertEqual(macros.p, 10, accuracy: 0.001,
                       "Frozen-macros invariant: p stays the entry-derived 10, not food.per100g.p (25).")
        XCTAssertEqual(macros.f, 5, accuracy: 0.001,
                       "Frozen-macros invariant: f stays the entry-derived 5, not food.per100g.f (15).")
        XCTAssertEqual(macros.c, 15, accuracy: 0.001,
                       "Frozen-macros invariant: c stays the entry-derived 15, not food.per100g.c (45).")
        let kcal = try XCTUnwrap(card.kcal, "kcal mirrors the entry-derived per-100 kcal.")
        XCTAssertEqual(kcal, 150, accuracy: 0.001,
                       "Frozen-macros invariant: kcal stays the entry-derived 150, not food.per100g.kcal (400).")
        let portionGrams = try XCTUnwrap(
            card.portionGrams,
            "The resolved Food contributes ONLY the portion: portionGrams == food.defaultServingG."
        )
        XCTAssertEqual(portionGrams, 45, accuracy: 0.001,
                       "portionGrams must come from food.defaultServingG (45), never nil or the entry's " +
                           "grams (200).")
    }

    func test_initEntryResolvedFoodSet_identityStillComesFromEntry_notFood() {
        let entry = DiaryEntry.makeMock(
            grams: 200,
            cachedMacros: CachedMacros(kcal: 300, p: 20, f: 10, c: 30),
            name: "Old Snack Name",
            brand: "OldBrand",
            isLiquid: true,
            emoji: "🍫",
            imageURL: "https://cdn.example.com/old.jpg"
        )
        let food = Food.makeMock(
            name: "New Snack Name",
            brand: "NewBrand",
            per100g: CachedMacros(kcal: 400, p: 25, f: 15, c: 45),
            defaultServingG: 45,
            isLiquid: false,
            emoji: "🍭",
            imageURL: "https://cdn.example.com/new.jpg"
        )
        let card = FoodPreviewCard(entry: entry, resolvedFood: food)
        XCTAssertEqual(
            card.name, "Old Snack Name",
            "Task spec §2: denormalised identity stays — name comes from entry even when a resolvedFood with " +
                "a different name loads. Catches: 'enrichment never renames' violated by preferring food.name."
        )
        XCTAssertEqual(
            card.brand, "OldBrand",
            "Task spec §2: brand stays entry-sourced even though food.brand differs."
        )
        XCTAssertEqual(
            card.emoji, "🍫",
            "Task spec §2: emoji stays entry-sourced even though food.emoji differs."
        )
        XCTAssertEqual(
            card.imageURL, "https://cdn.example.com/old.jpg",
            "Task spec §2: imageURL stays entry-sourced even though food.imageURL differs."
        )
    }

    func test_initEntryResolvedFoodSet_isLiquidStillFromEntry_notFood() {
        let entry = DiaryEntry.makeMock(grams: 200, isLiquid: true)
        let food = Food.makeMock(isLiquid: false)
        let card = FoodPreviewCard(entry: entry, resolvedFood: food)
        XCTAssertTrue(
            card.isLiquid,
            "Task spec §2: isLiquid == entry.isLiquid ?? false regardless of resolvedFood — entry says true, " +
                "food says false, entry must win. Catches: isLiquid wired to resolvedFood?.isLiquid instead."
        )
    }

    func test_initEntryResolvedFoodSet_defaultServingGNil_portionGramsNil() {
        let entry = DiaryEntry.makeMock(grams: 100)
        let food = Food.makeMock(defaultServingG: nil)
        let card = FoodPreviewCard(entry: entry, resolvedFood: food)
        XCTAssertNil(
            card.portionGrams,
            "Task spec §2: portionGrams == resolvedFood?.defaultServingG — nil defaultServingG must surface " +
                "as nil portionGrams, never a fallback default like the entry's grams or 100."
        )
    }
}
