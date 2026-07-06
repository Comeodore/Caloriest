import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class PrivateProfileCodableTests: FirestoreTestCase {

    func test_privateProfile_roundTrip_maintainGoal_targetAndDeficitAreNil_perSchema6() throws {
        let decoded = try firestoreRoundTrip(PrivateProfile.makeMockMaintain())
        XCTAssertEqual(decoded.goal, .maintain,
                       "CLAUDE.md §6: goal must survive round-trip")
        XCTAssertNil(decoded.targetKg,
                     "CLAUDE.md §6: targetKg is nil for maintain goal")
        XCTAssertNil(decoded.deficitPct,
                     "CLAUDE.md §6: deficitPct is nil for maintain goal")
    }

    func test_privateProfile_roundTrip_loseGoal_targetAndDeficitArePresent() throws {
        let original = PrivateProfile.makeMock(
            goal: .lose,
            targetKg: 70.0,
            deficitPct: -0.15
        )
        let decoded = try firestoreRoundTrip(original)
        XCTAssertEqual(decoded.goal, .lose)
        XCTAssertNotNil(decoded.targetKg,
                        "CLAUDE.md §6: targetKg must be present for lose goal")
        XCTAssertNotNil(decoded.deficitPct,
                        "CLAUDE.md §6: deficitPct must be present for lose goal")
    }

    func test_privateProfile_roundTrip_gainGoal_targetAndDeficitArePresent() throws {
        let original = PrivateProfile.makeMock(
            goal: .gain,
            targetKg: 85.0,
            deficitPct: 0.10
        )
        let decoded = try firestoreRoundTrip(original)
        XCTAssertEqual(decoded.goal, .gain)
        XCTAssertNotNil(decoded.targetKg,
                        "CLAUDE.md §6: targetKg must be present for gain goal")
        XCTAssertNotNil(decoded.deficitPct,
                        "CLAUDE.md §6: deficitPct must be present for gain goal")
    }

    func test_privateProfile_deficitPct_negativeForLose_perSchema6() throws {
        let original = PrivateProfile.makeMock(
            goal: .lose,
            targetKg: 70.0,
            deficitPct: -0.15
        )
        let decoded = try firestoreRoundTrip(original)
        let deficitPct = try XCTUnwrap(decoded.deficitPct)
        XCTAssertLessThan(deficitPct, 0,
                          "CLAUDE.md §6: deficitPct negative for lose — 'deficitPct == ±paceFraction, negative for lose'")
        XCTAssertEqual(deficitPct, -0.15, accuracy: 0.001,
                       "CLAUDE.md §6: deficitPct == -paceFraction == -0.15 for lose with paceFraction=0.15")
    }

    func test_privateProfile_deficitPct_positiveForGain_perSchema6() throws {
        let original = PrivateProfile.makeMock(
            goal: .gain,
            targetKg: 85.0,
            deficitPct: 0.10
        )
        let decoded = try firestoreRoundTrip(original)
        let deficitPct = try XCTUnwrap(decoded.deficitPct)
        XCTAssertGreaterThan(deficitPct, 0,
                             "CLAUDE.md §6: deficitPct positive for gain — 'positive for gain'")
        XCTAssertEqual(deficitPct, 0.10, accuracy: 0.001,
                       "CLAUDE.md §6: deficitPct == +paceFraction == +0.10 for gain with paceFraction=0.10")
    }

    func test_privateProfile_deficitPct_nilForMaintain_perSchema6() throws {
        let decoded = try firestoreRoundTrip(PrivateProfile.makeMockMaintain())
        XCTAssertNil(decoded.deficitPct,
                     "CLAUDE.md §6: deficitPct is nil for maintain goal — 'nil for maintain'")
    }

    func test_privateProfile_macroSplit_sumsTo1_afterDecode_perSchema7_4() throws {
        let decoded = try firestoreRoundTrip(PrivateProfile.makeMock(macroSplit: .default))
        let sum = decoded.macroSplit.protein + decoded.macroSplit.fat + decoded.macroSplit.carbs
        XCTAssertEqual(sum, 1.0, accuracy: 0.001,
                       "CLAUDE.md §6 / §7.4: macroSplit {p, f, c} must sum to 1.0; default is 30/30/40 per §7.4")
    }

    func test_privateProfile_sex_rawValueIsPreferNotToSay_notUnsaid_perSchema6() {
        XCTAssertEqual(Sex.preferNotToSay.rawValue, "preferNotToSay",
                       "CLAUDE.md §6: 'Sex.preferNotToSay, not unsaid. Wire-format stability over short labels.'")
    }

    func test_privateProfile_activity_veryActive_rawValueIsCamelCase_perSchema6() {
        XCTAssertEqual(ActivityLevel.veryActive.rawValue, "veryActive",
                       "CLAUDE.md §6: activity uses camelCase raw values — 'veryActive' not snake-case or kebab")
    }

    func test_privateProfile_roundTrip_preservesSexAndActivity() throws {
        let original = PrivateProfile.makeMock(sex: .female, activity: .veryActive)
        let decoded = try firestoreRoundTrip(original)
        XCTAssertEqual(decoded.sex, .female,
                       "CLAUDE.md §6: sex field must survive Firestore encode/decode round-trip")
        XCTAssertEqual(decoded.activity, .veryActive,
                       "CLAUDE.md §6: activity field must survive Firestore encode/decode round-trip")
    }

    func test_privateProfile_manualDailyKcalAndMacrosG_areNilByDefault_perSchema6_expectedFromSpec() throws {
        let decoded = try firestoreRoundTrip(PrivateProfile.makeMock())
        XCTAssertNil(decoded.manualDailyKcal,
                     "CLAUDE.md §6: manualDailyKcal is only set by the Daily Target editor's save() path; " +
                         "a profile that never opened the editor must decode with it nil, not 0. " +
                         "Catches a Firestore default materializing 0 instead of absence.")
        XCTAssertNil(decoded.manualMacrosG,
                     "CLAUDE.md §6: manualMacrosG must likewise be nil, not a zero-filled MacroTargetsG.")
    }

    func test_privateProfile_manualDailyKcalAndMacrosG_roundTripWhenPresent_perSchema6_expectedFromSpec() throws {
        var original = PrivateProfile.makeMock()
        original.manualDailyKcal = 1840
        original.manualMacrosG = MacroTargetsG(protein: 138.0, fat: 61.3, carbs: 184.0)
        let decoded = try firestoreRoundTrip(original)
        let manualDailyKcal = try XCTUnwrap(decoded.manualDailyKcal,
                                            "manualDailyKcal must survive the Firestore round trip once set.")
        XCTAssertEqual(manualDailyKcal, 1840,
                       "Catches the field being dropped or truncated by the Firestore encoder.")
        let manualMacrosG = try XCTUnwrap(decoded.manualMacrosG,
                                          "manualMacrosG must survive the Firestore round trip once set.")
        XCTAssertEqual(manualMacrosG.protein, 138.0, accuracy: 0.001,
                       "Catches manualMacrosG.protein losing precision or key-mismatching through the nested encode.")
        XCTAssertEqual(manualMacrosG.fat, 61.3, accuracy: 0.001,
                       "Catches manualMacrosG.fat losing precision or key-mismatching through the nested encode.")
        XCTAssertEqual(manualMacrosG.carbs, 184.0, accuracy: 0.001,
                       "Catches manualMacrosG.carbs losing precision or key-mismatching through the nested encode.")
    }

    func test_privateProfile_decodesLegacyDocWithPacePerWeekKey_ignoresIt_perSchema6() throws {
        let legacyDict: [String: Any] = [
            "sex": "male",
            "dateOfBirth": Timestamp(date: Date(timeIntervalSince1970: 0)),
            "heightCm": 180.0,
            "activity": "moderate",
            "goal": "lose",
            "targetKg": 75.0,
            "deficitPct": -0.15,
            "pacePerWeekKg": 0.42,
            "macroSplit": ["p": 0.30, "f": 0.30, "c": 0.40],
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(legacyDict, as: PrivateProfile.self)
        XCTAssertEqual(decoded.goal, .lose,
                       "CLAUDE.md §6: schema change — pacePerWeekKg is no longer stored; decode of legacy doc " +
                           "with the old key must not throw")
        let deficitPct = try XCTUnwrap(decoded.deficitPct,
                                       "CLAUDE.md §6: deficitPct sole persisted pace; legacy -0.15 must decode " +
                                           "intact even when pacePerWeekKg present")
        XCTAssertEqual(deficitPct, -0.15, accuracy: 0.001,
                       "CLAUDE.md §6: deficitPct == -0.15 must survive legacy-doc decode")
        let targetKg = try XCTUnwrap(decoded.targetKg,
                                     "CLAUDE.md §6: targetKg must decode intact from legacy doc")
        XCTAssertEqual(targetKg, 75.0, accuracy: 0.001,
                       "CLAUDE.md §6: targetKg == 75.0 must survive legacy-doc decode")
    }
}
