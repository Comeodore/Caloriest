import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class UsernameViewModelTests: BaseTestCase {

    func test_init_defaultPillState_isEmpty_perSchema5_3() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        XCTAssertEqual(vm.state, .empty,
                       "CLAUDE.md §5.3: 'Four pill states: available/taken/short/invalid + empty no-pill resting state'; " +
                           "VM starts in .empty (no-pill) resting state")
    }

    func test_typed_emptyString_pillStateRemains_empty() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = ""
        XCTAssertEqual(vm.state, .empty,
                       "CLAUDE.md §5.3: empty input → pill state stays .empty")
    }

    func test_typed_singleLowercaseLetter_pillStateBecomes_short() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "a"
        XCTAssertEqual(vm.state, .short,
                       "CLAUDE.md §5.3: 'Regex ^[a-z][a-z0-9_]{2,19}$' — 1-char input is too short; " +
                           "count < 3 → .short pill state")
    }

    func test_typed_twoCharInput_pillStateBecomes_short() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "ab"
        XCTAssertEqual(vm.state, .short,
                       "CLAUDE.md §5.3: regex requires minimum 3 chars (1 letter + 2 more); " +
                           "2-char input → .short")
    }

    func test_typed_startsWithDigit_pillStateBecomes_invalid() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "1abc"
        XCTAssertEqual(vm.state, .invalid,
                       "CLAUDE.md §5.3: regex '^[a-z]' requires first char to be lowercase letter; " +
                           "digit-first input → .invalid")
    }

    func test_typed_startsWithUnderscore_pillStateBecomes_invalid() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "_abc"
        XCTAssertEqual(vm.state, .invalid,
                       "CLAUDE.md §5.3: regex '^[a-z]' — underscore-first input does not start with lowercase letter; → .invalid")
    }

    func test_typed_setsLowercaseAndStripsSpecialChars_perSchema5_3() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "Foo_Bar99!"
        XCTAssertEqual(vm.typed, "foo_bar99",
                       "CLAUDE.md §5.3: 'Input is lowercased and [^a-z0-9_] stripped'; " +
                           "uppercase letters lowercased, spaces and ! stripped")
    }

    func test_typed_stripsSpaces_perSchema5_3() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "hello world"
        XCTAssertEqual(vm.typed, "helloworld",
                       "CLAUDE.md §5.3: [^a-z0-9_] stripped — spaces removed")
    }

    func test_typed_capsAt20Chars_perSchema5_3() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "abcdefghijklmnopqrstuvwxyz"
        XCTAssertEqual(vm.typed.count, 20,
                       "CLAUDE.md §5.3: 'capped at 20' — input longer than 20 chars is truncated to 20")
    }

    func test_typed_doesNotCallIsTakenImmediately_perDebounceContract() async throws {
        let mock = MockUsernameRepository()
        let vm = UsernameViewModel(repo: mock)

        vm.typed = "alice"

        try await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(mock.isTakenCallCount, 0,
                       "CLAUDE.md §5.3: '380 ms debounce' — isTaken must NOT be called immediately on input change; " +
                           "100 ms is still within the debounce window")
    }

    func test_typed_validUnclaimedName_afterDebounce_pillStateBecomes_available() async {
        let mock = MockUsernameRepository()
        mock.isTakenHandler = { _ in false }
        let vm = UsernameViewModel(repo: mock)

        vm.typed = "alice_test"

        await pollUntil(timeout: 1.5) { vm.state == .available }

        XCTAssertEqual(vm.state, .available,
                       "CLAUDE.md §5.3: valid format + not taken → pill state .available after debounce + Firestore check")
        XCTAssertEqual(mock.isTakenCallCount, 1,
                       "CLAUDE.md §5.3: exactly one isTaken call after debounce for a valid candidate")
        XCTAssertEqual(mock.isTakenLastArg, "alice_test",
                       "CLAUDE.md §5.3: isTaken called with the normalized candidate value")
    }

    func test_typed_validClaimedName_afterDebounce_pillStateBecomes_taken() async {
        let mock = MockUsernameRepository()
        mock.isTakenHandler = { _ in true }
        let vm = UsernameViewModel(repo: mock)

        vm.typed = "bob_taken"

        await pollUntil(timeout: 1.5) { vm.state == .taken }

        XCTAssertEqual(vm.state, .taken,
                       "CLAUDE.md §5.3: valid format + isTaken returns true → pill state .taken")
    }

    func test_pillState_validInput_observedTrajectoryIs_emptyThenAvailable_perSchema5_3_noCheckingState() async throws {
        let mock = MockUsernameRepository()
        mock.isTakenHandler = { _ in
            try await Task.sleep(for: .milliseconds(50))
            return false
        }
        let vm = UsernameViewModel(repo: mock)

        var observedStates: [UsernamePillState] = [vm.state]
        vm.typed = "carol123"

        var elapsed = 0
        while elapsed < 600 {
            try await Task.sleep(for: .milliseconds(20))
            elapsed += 20
            observedStates.append(vm.state)
        }

        let observedSet = Set(observedStates)
        XCTAssertEqual(observedSet, Set<UsernamePillState>([.empty, .available]),
                       "CLAUDE.md §5.3: 'The prototype's fifth state checking is deliberately omitted in the iOS build; " +
                           "the pill instead keeps the previous state visible during the 380 ms debounce + Firestore roundtrip, " +
                           "then transitions directly.' For a well-formed (≥3 chars, lowercase-first, non-reserved) value with " +
                           "isTaken returning false, the observed trajectory must be exactly {.empty, .available} — " +
                           "no transient .short / .invalid / .taken state and no proxy for the omitted 'Checking…' state.")
        XCTAssertEqual(observedStates.first, .empty,
                       "CLAUDE.md §5.3: VM starts in .empty no-pill resting state before typed is assigned.")
        XCTAssertEqual(observedStates.last, .available,
                       "CLAUDE.md §5.3: after debounce (380 ms) + mock isTaken roundtrip (50 ms) settles, " +
                           "the terminal state for a valid unclaimed name is .available.")
    }

    func test_typed_keepsPriorPillState_duringDebounceForValidInput_perSchema5_3_staleStateTradeoff() async {
        let mock = MockUsernameRepository()
        mock.isTakenHandler = { _ in false }
        let vm = UsernameViewModel(repo: mock)

        vm.typed = "alice_test"
        await pollUntil(timeout: 1.5) { vm.state == .available }

        XCTAssertEqual(vm.state, .available,
                       "Pre-condition: 'alice_test' is valid and available")

        vm.typed = "alice_testz"

        let stateAfterRetyping = vm.state
        XCTAssertEqual(stateAfterRetyping, .available,
                       "CLAUDE.md §5.3: 'the pill keeps the previous state visible during the 380 ms debounce'; " +
                           "typing an additional char that is still well-formed keeps .available until next debounce fires")
    }

    func test_forceTaken_setsStateToTaken_immediately() {
        let vm = UsernameViewModel(repo: MockUsernameRepository())
        vm.typed = "alice_test"
        vm.forceTaken()
        XCTAssertEqual(vm.state, .taken,
                       "CLAUDE.md §5.4: on Reveal collision, draft.usernameClaimError = true and router pops to Username; " +
                           "UsernameViewModel.forceTaken() sets .taken immediately for the bounce-back UX")
    }

    func test_reservedUsername_afterNormalization_pillStateBecomes_taken() {
        let mock = MockUsernameRepository()
        let vm = UsernameViewModel(repo: mock)

        let reserved = "admin"
        XCTAssertTrue(ReservedUsernames.contains(reserved),
                      "Pre-condition: \"admin\" must be in ReservedUsernames.set — Caloriest/Domain/ReservedUsernames.swift")
        vm.typed = reserved

        XCTAssertEqual(vm.state, .taken,
                       "CLAUDE.md §8: 'Reserved usernames live in the rules file, mirrored in ReservedUsernames.swift'; " +
                           "a reserved username (well-formed, ≥3 chars) is treated as .taken immediately (no network call needed)")
        XCTAssertEqual(mock.isTakenCallCount, 0,
                       "CLAUDE.md §5.3: reserved names are rejected locally before the debounce + Firestore check")
    }
}
