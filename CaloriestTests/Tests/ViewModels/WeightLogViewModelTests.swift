import XCTest
@testable import Caloriest

@MainActor
final class WeightLogViewModelTests: BaseTestCase {

    private func makeVM(
        initialKg: Double? = 70,
        day: CalendarDay = CalendarDay(year: 2026, month: 3, day: 15),
        repository: WeightRepositoryProtocol = MockWeightRepository()
    ) -> WeightLogViewModel {
        WeightLogViewModel(initialKg: initialKg, day: day, repository: repository)
    }

    func test_init_wholeNumberPrefill_formatsWithoutDecimal_expectedFromSpec() {
        let vm = makeVM(initialKg: 95.0)
        XCTAssertEqual(
            vm.text, "95",
            "Spec (handoff): 'prefill formatting (\"95\" not \"95.0\")' via MacroFormat.oneDecimal trimming " +
                "trailing zeros. Catches: a raw %.1f format that would print \"95.0\"."
        )
    }

    func test_init_fractionalPrefill_keepsOneDecimal_expectedFromSpec() {
        let vm = makeVM(initialKg: 95.4)
        XCTAssertEqual(
            vm.text, "95.4",
            "A genuinely fractional prefill must keep its one decimal place. Catches: an int-truncating " +
                "formatter that would drop the .4 entirely."
        )
    }

    func test_init_nilPrefill_startsWithEmptyText_expectedFromSpec() {
        let vm = makeVM(initialKg: nil)
        XCTAssertEqual(
            vm.text, "",
            "Spec: no prior weight logged means the field starts empty, never a fabricated 0. Catches: a " +
                "'?? 0' default that would prefill a bogus zero weight."
        )
    }

    func test_canSave_emptyText_isFalse_expectedFromSpec() {
        let vm = makeVM(initialKg: nil)
        XCTAssertFalse(
            vm.canSave,
            "Spec: an unparseable/empty field must disable Save. Catches: canSave ignoring parsedKg entirely."
        )
    }

    func test_canSave_validText_notSaving_isTrue_expectedFromSpec() {
        let vm = makeVM(initialKg: 70)
        vm.setText("71.5")
        XCTAssertTrue(vm.canSave, "A parseable value while not mid-save must enable Save.")
    }

    func test_canSave_whileSaving_isFalse_evenWithValidText_expectedFromSpec() {
        let vm = makeVM(initialKg: 70)
        vm.saving = true
        XCTAssertFalse(
            vm.canSave,
            "Spec: Save must disable itself while a save is already in flight, regardless of a valid parsed " +
                "value. Catches: canSave only checking parsedKg and ignoring the saving flag."
        )
    }

    func test_commitClamp_aboveMax_clampsTextTo220_bumpsClampCount_expectedFromSpec() {
        let vm = makeVM(initialKg: 70)
        vm.setText("250")
        vm.commitClamp()
        XCTAssertEqual(
            vm.text, "220",
            "Spec (docs/features/weight.md Logging): 'Range 30-220 kg ... Out-of-range commits clamp'. " +
                "WeightLimits.clamp(250) == 220. Catches: the clamp using a stale/different ceiling."
        )
        XCTAssertEqual(vm.clampCount, 1, "Clamping an out-of-range value must bump the haptic-trigger counter.")
    }

    func test_commitClamp_belowMin_clampsTextTo30_bumpsClampCount_expectedFromSpec() {
        let vm = makeVM(initialKg: 70)
        vm.setText("29.9")
        vm.commitClamp()
        XCTAssertEqual(vm.text, "30", "WeightLimits.clamp(29.9) == 30.")
        XCTAssertEqual(vm.clampCount, 1)
    }

    func test_commitClamp_inRangeValue_leavesTextUnchanged_noClampCountBump_expectedFromSpec() {
        let vm = makeVM(initialKg: 70)
        vm.setText("71.2")
        vm.commitClamp()
        XCTAssertEqual(
            vm.text, "71.2",
            "Spec (handoff): 'no bump in range'. An already-valid value must not be rewritten or reformatted. " +
                "Catches: commitClamp unconditionally reformatting text even when clamped == kg."
        )
        XCTAssertEqual(
            vm.clampCount, 0,
            "Catches: clampCount incrementing unconditionally regardless of whether a clamp actually occurred."
        )
    }

    func test_commitClamp_emptyText_doesNothing_noCrash_expectedFromSpec() {
        let vm = makeVM(initialKg: nil)
        vm.commitClamp()
        XCTAssertEqual(
            vm.text, "",
            "Spec: an unparseable field has nothing to clamp — the guard on parsedKg must exit harmlessly. " +
                "Catches: a force-unwrap of parsedKg crashing on empty text."
        )
        XCTAssertEqual(vm.clampCount, 0)
    }

    func test_setText_clearsSaveFailed_afterAFailedSave_expectedFromSpec() async {
        let repository = MockWeightRepository()
        repository.upsertError = NSError(domain: "test.weight", code: 1)
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("75")
        _ = await vm.save(uid: "user-1")
        XCTAssertTrue(vm.saveFailed, "Precondition: the prior save attempt must have failed and raised the flag.")

        vm.setText("76")

        XCTAssertFalse(
            vm.saveFailed,
            "Spec: editing the field after a failed save must clear the inline error so retyping isn't stuck " +
                "showing a stale failure. Catches: setText never resetting saveFailed."
        )
    }

    func test_setText_sameValueAsCurrent_isEarlyReturnGuard_doesNotClearSaveFailed_expectedFromSpec() async {
        let repository = MockWeightRepository()
        repository.upsertError = NSError(domain: "test.weight", code: 1)
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("75")
        _ = await vm.save(uid: "user-1")
        XCTAssertTrue(vm.saveFailed, "Precondition: the prior save attempt must have failed.")

        vm.setText("75")

        XCTAssertTrue(
            vm.saveFailed,
            "Spec: setText guards 'text != value else return' BEFORE clearing saveFailed — re-setting the " +
                "identical text is a no-op that must leave the stale failure flag exactly as it was. Catches: " +
                "the early-return guard being dropped, which would clear saveFailed even on a value the field " +
                "already holds."
        )
    }

    func test_save_outOfRangeText_clampsBeforeWriting_repositoryReceivesClampedValue_expectedFromSpec() async {
        let repository = MockWeightRepository()
        let day = CalendarDay(year: 2026, month: 3, day: 15)
        let vm = makeVM(initialKg: 70, day: day, repository: repository)
        vm.setText("250")

        let result = await vm.save(uid: "user-1")

        XCTAssertTrue(result, "The repository call still succeeds after the pre-write clamp.")
        XCTAssertEqual(
            vm.text, "220",
            "Spec (handoff): 'save(uid:) clamps BEFORE writing'. commitClamp() must run and rewrite the " +
                "display text before the network call fires."
        )
        XCTAssertEqual(
            repository.upsertLastKg, 220,
            "Spec (handoff): 'mock receives (uid, injected day, clamped kg)'. The repository must receive the " +
                "CLAMPED 220, never the raw pre-clamp 250. Catches: save() clamping the VM's own text but " +
                "forwarding the stale unclamped kg to the repository call."
        )
        XCTAssertEqual(repository.upsertLastUid, "user-1", "Catches: the uid argument dropped or hardcoded.")
        XCTAssertEqual(
            repository.upsertLastDay, day,
            "Catches: save() using CalendarDay.today() internally instead of the VM's injected 'day', which " +
                "would silently break the deliberate today-only v1 scope if a caller ever injects a non-today day."
        )
    }

    func test_save_inRangeText_doesNotAlterValue_expectedFromSpec() async throws {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("71.3")

        _ = await vm.save(uid: "user-2")

        XCTAssertEqual(vm.text, "71.3", "An in-range value must reach the repository unmodified.")
        let kg = try XCTUnwrap(repository.upsertLastKg, "The repository must have been called with a value.")
        XCTAssertEqual(kg, 71.3, accuracy: 0.0001)
    }

    func test_save_success_returnsTrue_leavesSaveFailedFalse_resetsSaving_expectedFromSpec() async {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("72")

        let result = await vm.save(uid: "user-3")

        XCTAssertTrue(result, "Spec: a successful repository call must return true.")
        XCTAssertFalse(vm.saveFailed, "A successful save must not leave a stale failure flag raised.")
        XCTAssertFalse(vm.saving, "Spec: saving must reset to false once the repository call settles.")
        XCTAssertEqual(repository.upsertCallCount, 1, "Catches: save() calling the repository zero or multiple times.")
    }

    func test_save_repositoryThrows_setsSaveFailedTrue_returnsFalse_resetsSaving_expectedFromSpec() async {
        let repository = MockWeightRepository()
        repository.upsertError = NSError(domain: "test.weight", code: 2)
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("72")

        let result = await vm.save(uid: "user-4")

        XCTAssertFalse(result, "Spec: a thrown repository error must surface as a false return.")
        XCTAssertTrue(vm.saveFailed, "Spec (docs/features/weight.md Logging): 'failure keeps the sheet with inline error (VM saveFailed)'.")
        XCTAssertFalse(vm.saving, "saving must reset to false on the error path too, not only on success.")
    }

    func test_save_emptyText_returnsFalse_neverCallsRepository_expectedFromSpec() async {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: nil, repository: repository)

        let result = await vm.save(uid: "user-5")

        XCTAssertFalse(result, "Spec: an unparseable field must fail save() outright.")
        XCTAssertEqual(
            repository.upsertCallCount, 0,
            "Catches: save() calling the repository with a bogus default (e.g. 0 kg) instead of bailing out " +
                "before the parsedKg guard."
        )
    }

    func test_save_whileAlreadySaving_returnsFalseImmediately_doesNotCallRepositoryAgain_expectedFromSpec() async {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("72")
        vm.saving = true

        let result = await vm.save(uid: "user-6")

        XCTAssertFalse(result, "Spec: 'guard !saving' — a re-entrant call while a save is already in flight must bail out.")
        XCTAssertEqual(
            repository.upsertCallCount, 0,
            "The guard must short-circuit BEFORE touching the repository. Catches: the guard reading saving " +
                "but still calling through to the repository underneath it."
        )
        XCTAssertTrue(vm.saving, "The early-return guard never started a new attempt, so it is not this call's flag to clear.")
    }
}
