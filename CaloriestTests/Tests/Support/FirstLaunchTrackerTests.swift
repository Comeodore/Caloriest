import XCTest
@testable import Caloriest

@MainActor
final class FirstLaunchTrackerTests: BaseTestCase {

    func test_currentBuildSignature_isStableWithinRun_repeatedReadsAreEqual() {
        let first = FirstLaunchTracker.currentBuildSignature()
        let second = FirstLaunchTracker.currentBuildSignature()

        XCTAssertEqual(first, second,
                       "Spec source: FirstLaunchTracker.currentBuildSignature() composes CFBundleShortVersionString + " +
                           "CFBundleVersion — both stable for the lifetime of a process, so two reads within a run MUST " +
                           "be identical for isFirstLaunchOfBuild()'s string comparison to be meaningful (owner directive: " +
                           "compare only version+build numbers).")
    }

    func test_currentBuildSignature_isNonEmpty_degradesToSentinelNeverCrashes() {
        XCTAssertFalse(FirstLaunchTracker.currentBuildSignature().isEmpty,
                       "Owner directive: if either CFBundleShortVersionString or CFBundleVersion is missing from the " +
                           "bundle info dictionary, the helper falls back to a stable non-empty sentinel so detection " +
                           "degrades rather than crashing. Spec source: FirstLaunchTracker.currentBuildSignature() guard.")
    }

    func test_currentBuildSignature_whenVersionPresent_isTwoPipeSeparatedNonEmptyFields() {
        let signature = FirstLaunchTracker.currentBuildSignature()

        if signature == "caloriest.build.signature.unavailable" {
            return
        }

        let components = signature.split(separator: "|", omittingEmptySubsequences: false).map(String.init)

        XCTAssertEqual(components.count, 2,
                       "Spec source: currentBuildSignature() is \"<shortVersion>|<bundleVersion>\" — exactly two " +
                           "pipe-separated fields when version info is present (owner directive: drop the LC_UUID/mtime " +
                           "discriminator, compare only version+build).")

        for field in components {
            XCTAssertFalse(field.isEmpty,
                           "Spec source: both the shortVersion and bundleVersion fields are non-empty when present.")
        }
    }

    func test_isFirstLaunchOfBuild_emptyDefaults_returnsTrue() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                      "Spec source: isFirstLaunchOfBuild() compares the stored signature against the current one; an " +
                          "empty store has no stored signature, so the build reads as a first launch.")
    }

    func test_isFirstLaunchOfBuild_afterPersist_returnsFalse() throws {
        let suiteName = "FirstLaunchTrackerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        FirstLaunchTracker.persistLaunched(defaults: defaults)

        XCTAssertFalse(FirstLaunchTracker.isFirstLaunchOfBuild(defaults: defaults),
                       "Spec source: persistLaunched() stores the current signature; immediately afterward the stored " +
                           "signature equals the current one, so the same binary reads as not-first-launch (store/compare " +
                           "round-trip).")
    }
}
