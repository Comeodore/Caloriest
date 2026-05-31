@testable import Caloriest
import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest

@MainActor
final class PrivateProfileCodableTests: FirestoreTestCase {

    func test_privateProfile_roundTrip_maintainGoal_paceAndTargetAreNil_perSchema5_3() throws {
        let decoded = try firestoreRoundTrip(PrivateProfile.makeMockMaintain())
        XCTAssertEqual(decoded.goal, .maintain,
            "CLAUDE.md §6: goal must survive round-trip")
        XCTAssertNil(decoded.pacePerWeekKg,
            "CLAUDE.md §5.3 / §6: pacePerWeekKg is nil for maintain goal")
        XCTAssertNil(decoded.targetKg,
            "CLAUDE.md §6: targetKg is nil for maintain goal")
        XCTAssertNil(decoded.deficitPct,
            "CLAUDE.md §6: deficitPct is nil for maintain goal")
    }

    func test_privateProfile_roundTrip_loseGoal_paceAndTargetAndDeficitArePresent() throws {
        let original = PrivateProfile.makeMock(
            goal: .lose,
            pacePerWeekKg: 0.42,
            targetKg: 70.0,
            deficitPct: -0.15
        )
        let decoded = try firestoreRoundTrip(original)
        XCTAssertEqual(decoded.goal, .lose)
        XCTAssertNotNil(decoded.pacePerWeekKg,
            "CLAUDE.md §6: pacePerWeekKg must be present for lose goal")
        XCTAssertNotNil(decoded.targetKg,
            "CLAUDE.md §6: targetKg must be present for lose goal")
        XCTAssertNotNil(decoded.deficitPct,
            "CLAUDE.md §6: deficitPct must be present for lose goal")
    }

    func test_privateProfile_roundTrip_gainGoal_paceAndTargetAndDeficitArePresent() throws {
        let original = PrivateProfile.makeMock(
            goal: .gain,
            pacePerWeekKg: 0.21,
            targetKg: 85.0,
            deficitPct: 0.10
        )
        let decoded = try firestoreRoundTrip(original)
        XCTAssertEqual(decoded.goal, .gain)
        XCTAssertNotNil(decoded.pacePerWeekKg,
            "CLAUDE.md §6: pacePerWeekKg must be present for gain goal")
        XCTAssertNotNil(decoded.targetKg,
            "CLAUDE.md §6: targetKg must be present for gain goal")
        XCTAssertNotNil(decoded.deficitPct,
            "CLAUDE.md §6: deficitPct must be present for gain goal")
    }

    func test_privateProfile_deficitPct_negativeForLose_perSchema6() throws {
        let original = PrivateProfile.makeMock(
            goal: .lose,
            pacePerWeekKg: 0.42,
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
            pacePerWeekKg: 0.21,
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
}
