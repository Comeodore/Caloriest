@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class DiaryEntryCodableTests: FirestoreTestCase {

    func test_diaryEntry_roundTrip_preservesAllFields_perSchema6() throws {
        let original = DiaryEntry.makeMock(
            day: "2026-05-27",
            meal: .lunch,
            foodId: "food-abc",
            grams: 250,
            cachedMacros: CachedMacros(kcal: 310, p: 12, f: 6, c: 55)
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/uid/diary/entry-1")
        XCTAssertEqual(decoded.day, "2026-05-27",
                       "CLAUDE.md §6: day field must survive round-trip")
        XCTAssertEqual(decoded.meal, .lunch,
                       "CLAUDE.md §6: meal field must survive round-trip")
        XCTAssertEqual(decoded.foodId, "food-abc",
                       "CLAUDE.md §6: foodId field must survive round-trip")
        XCTAssertEqual(decoded.grams, 250,
                       "CLAUDE.md §6: grams field must survive round-trip")
        XCTAssertEqual(decoded.cachedMacros.kcal, 310, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.kcal must survive round-trip")
        XCTAssertEqual(decoded.cachedMacros.p, 12, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.p must survive round-trip")
        XCTAssertEqual(decoded.cachedMacros.f, 6, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.f must survive round-trip")
        XCTAssertEqual(decoded.cachedMacros.c, 55, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.c must survive round-trip")
    }

    func test_diaryEntry_decode_acceptsLegacyMealSnack_asOther_defensiveShim() throws {
        let legacyDict: [String: Any] = [
            "day": "2026-05-27",
            "meal": "snack",
            "grams": 100.0,
            "cachedMacros": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: DiaryEntry.self,
                                              documentPath: "users/uid/diary/entry-1")
        XCTAssertEqual(decoded.meal, .other,
                       "Models/Meal.swift:17 shim: 'case \"other\", \"snack\": self = .other' — " +
                           "legacy 'snack' docs must decode to .other")
    }

    func test_diaryEntry_meal_rawValueIs_otherNotSnacks_perSchema6() {
        XCTAssertEqual(Meal.other.rawValue, "other",
                       "CLAUDE.md §6: 'The fourth meal slot is named \"other\", not \"snacks\"'")
    }

    func test_diaryEntry_day_isStringInIsoFormat_notTimestamp_perSchema6() throws {
        let entry = DiaryEntry.makeMock(day: "2026-05-27")
        let dict = try Firestore.Encoder().encode(entry)
        let dayValue = try XCTUnwrap(dict["day"],
                                     "CLAUDE.md §6: 'day' key must be present in encoded dict")
        XCTAssertTrue(dayValue is String,
                      "CLAUDE.md §6: day must encode as String not Timestamp — " +
                          "'Stored as ISO 8601 YYYY-MM-DD ... Never store a raw instant'")
        let dayString = try XCTUnwrap(dayValue as? String)
        let isoPattern = try NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
        let range = NSRange(dayString.startIndex..., in: dayString)
        XCTAssertEqual(isoPattern.numberOfMatches(in: dayString, range: range), 1,
                       "CLAUDE.md §6: day must match YYYY-MM-DD format, got '\(dayString)'")
    }

    func test_diaryEntry_grams_isNumber_notString() throws {
        let entry = DiaryEntry.makeMock(grams: 150.5)
        let dict = try Firestore.Encoder().encode(entry)
        let gramsValue = try XCTUnwrap(dict["grams"],
                                       "CLAUDE.md §6: 'grams' key must be present in encoded dict")
        let isNumeric = gramsValue is Double || gramsValue is Int || gramsValue is NSNumber
        XCTAssertTrue(isNumeric,
                      "CLAUDE.md §6: grams is 'number' in the schema — must encode as numeric, not String")
    }

    func test_diaryEntry_cachedMacros_kcalProteinFatCarbs_roundTrip() throws {
        let macros = CachedMacros(kcal: 420.5, p: 18.3, f: 9.1, c: 65.2)
        let entry = DiaryEntry.makeMock(cachedMacros: macros)
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/entry-2")
        XCTAssertEqual(decoded.cachedMacros.kcal, 420.5, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.kcal inner struct must round-trip cleanly")
        XCTAssertEqual(decoded.cachedMacros.p, 18.3, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.p round-trip")
        XCTAssertEqual(decoded.cachedMacros.f, 9.1, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.f round-trip")
        XCTAssertEqual(decoded.cachedMacros.c, 65.2, accuracy: 0.001,
                       "CLAUDE.md §6: cachedMacros.c round-trip")
    }

    func test_diaryEntry_brand_roundTrips_perSchema6() throws {
        let entry = DiaryEntry.makeMock(name: "Rye Bread", brand: "Цар Хліб")
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/entry-brand")
        XCTAssertEqual(decoded.brand, "Цар Хліб",
                       "CLAUDE.md §6: diary 'brand' (denormalised at write time, like name/cachedMacros) must survive round-trip")
    }

    func test_diaryEntry_decode_legacyDocWithoutBrand_isNil_perSchema6() throws {
        let legacyDict: [String: Any] = [
            "day": "2026-05-27",
            "meal": "breakfast",
            "grams": 100.0,
            "cachedMacros": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: DiaryEntry.self,
                                              documentPath: "users/uid/diary/legacy")
        XCTAssertNil(decoded.brand,
                     "CLAUDE.md §6: 'brand' is optional — pre-existing diary docs without the key decode to nil")
    }

    func test_diaryEntry_foodIdNil_isPermitted_perSchema6() throws {
        let entry = DiaryEntry.makeMock(foodId: nil)
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/entry-3")
        XCTAssertNil(decoded.foodId,
                     "CLAUDE.md §6: foodId is 'string?' — nil must survive round-trip")
    }

    func test_diaryEntry_allMealCases_roundTripWithCorrectRawValues_perSchema6() throws {
        let expectedRawValues: [Meal: String] = [
            .breakfast: "breakfast",
            .lunch: "lunch",
            .dinner: "dinner",
            .other: "other"
        ]
        for (meal, expectedRaw) in expectedRawValues {
            XCTAssertEqual(meal.rawValue, expectedRaw,
                           "CLAUDE.md §6: meal '\(meal)' must have raw value '\(expectedRaw)'")
            let entry = DiaryEntry.makeMock(meal: meal)
            let decoded = try firestoreRoundTrip(entry,
                                                 documentPath: "users/uid/diary/\(meal.rawValue)")
            XCTAssertEqual(decoded.meal, meal,
                           "CLAUDE.md §6: meal '\(meal)' must round-trip correctly")
        }
    }

    func test_diaryEntry_isLiquidTrue_roundTrips_perSchema6() throws {
        let entry = DiaryEntry.makeMock(isLiquid: true)
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/liquid-entry")
        XCTAssertEqual(
            decoded.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: DiaryEntry.isLiquid=true must survive Firestore round-trip. " +
                "Catches: encoder omitting the field, decoder returning nil for explicit true"
        )
    }

    func test_diaryEntry_isLiquidFalse_roundTrips_perSchema6() throws {
        let entry = DiaryEntry.makeMock(isLiquid: false)
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/solid-entry")
        let decodedValue = decoded.isLiquid
        XCTAssertTrue(
            decodedValue == nil || decodedValue == false,
            "CLAUDE.md §6 + isLiquid spec: DiaryEntry.isLiquid=false must survive round-trip as false or nil. " +
                "Absent ≡ solid/g per spec. " +
                "Catches: decoder returning true for a stored false value"
        )
    }

    func test_diaryEntry_imageURL_roundTrips_perImageWiringSpec() throws {
        let entry = DiaryEntry.makeMock(imageURL: "https://caloriest-api.comeodore.services/v1/image/rye-bread")
        let decoded = try firestoreRoundTrip(entry, documentPath: "users/uid/diary/entry-image")
        XCTAssertEqual(
            decoded.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/rye-bread",
            "Task spec (image wiring): DiaryEntry.imageURL is denormalised at write time (frozen, like " +
                "cachedMacros/name/brand per CLAUDE.md §6) and must survive round-trip. " +
                "Catches: the field being dropped by the encoder."
        )
    }

    func test_diaryEntry_decode_legacyDocWithoutImageURL_isNil_perImageWiringSpec() throws {
        let legacyDict: [String: Any] = [
            "day": "2026-05-27",
            "meal": "breakfast",
            "grams": 100.0,
            "cachedMacros": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: DiaryEntry.self,
                                              documentPath: "users/uid/diary/legacy-no-image")
        XCTAssertNil(
            decoded.imageURL,
            "Task spec: pre-existing diary docs written before the image feature landed have no imageURL key — " +
                "must decode to nil, never crash. Catches: a non-optional field breaking legacy-doc decode."
        )
    }

    func test_diaryEntry_decode_legacyDocWithEmojiKey_ignoresKey_doesNotThrow_perEmojiRemovalSpec() throws {
        let legacyDict: [String: Any] = [
            "day": "2026-05-27",
            "meal": "breakfast",
            "grams": 100.0,
            "cachedMacros": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "emoji": "🍞",
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: DiaryEntry.self,
                                              documentPath: "users/uid/diary/legacy-emoji")
        XCTAssertEqual(
            decoded.day, "2026-05-27",
            "Emoji-removal spec: a legacy diary doc still carrying an 'emoji' key must decode without throwing — " +
                "DiaryEntry no longer declares an emoji property so the unrecognized key is simply ignored. " +
                "Catches: a decode failure caused by leftover strict-decoding logic for the removed key."
        )
    }

    func test_diaryEntry_isLiquidAbsent_decodesAsNil_perSchema6() throws {
        let legacyDict: [String: Any] = [
            "day": "2026-05-27",
            "meal": "breakfast",
            "grams": 100.0,
            "cachedMacros": ["kcal": 100.0, "p": 5.0, "f": 2.0, "c": 10.0],
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: DiaryEntry.self,
                                              documentPath: "users/uid/diary/legacy-solid")
        XCTAssertNil(
            decoded.isLiquid,
            "CLAUDE.md §6 + isLiquid spec: 'absent ≡ solid/g'. " +
                "A DiaryEntry without the isLiquid key must decode to nil, not false or true. " +
                "Catches: a default-value shim that forces false for missing key, breaking nil semantics"
        )
    }
}
