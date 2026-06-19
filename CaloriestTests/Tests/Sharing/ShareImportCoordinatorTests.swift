import XCTest
@testable import Caloriest

@MainActor
final class ShareImportCoordinatorTests: BaseTestCase {

    private func makeMockDish(name: String = "Test Dish") -> Dish {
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

    private func makeValidImportURL(token: String = "test-token-abc") throws -> URL {
        try XCTUnwrap(
            RecipeShareLinkBuilder.universalLink(token: token),
            "Test precondition: universalLink(token:) must return non-nil for a non-empty token."
        )
    }

    func test_initialState_isIdle_expectedFromSpec() {
        let coordinator = ShareImportCoordinator(repository: MockSharedRecipeRepository())

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: ShareImportCoordinator starts in .idle — no pending import on fresh launch. " +
                "Mutant: initial state is .loading or .pending([]) → import sheet fires on every cold launch."
        )
    }

    func test_handleIncomingURL_validUniversalLink_returnsTrueAndTransitionsToLoading_expectedFromSpec() throws {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        let result = coordinator.handleIncoming(url: url)

        XCTAssertTrue(
            result,
            "Spec §7.8: a valid caloriest Universal Link must be consumed — returns true signals to " +
                "onOpenURL handler that this agent consumed it. " +
                "Mutant: parseImportToken guard fails on valid URL → returns false, import never fires."
        )
        XCTAssertEqual(
            coordinator.state,
            .loading,
            "Spec §7.8: immediately after handleIncoming(url:) the state must be .loading " +
                "(before the async fetch completes). " +
                "Mutant: state stays .idle until fetch completes → no progress indicator shown during the fetch."
        )
    }

    func test_handleIncomingURL_nonHttpsURL_returnsFalse_stateRemainsIdle_expectedFromSpec() throws {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try XCTUnwrap(URL(string: "ftp://caloriest.comeodore.services/r/abc123"))

        let result = coordinator.handleIncoming(url: url)

        XCTAssertFalse(
            result,
            "Spec §7.8: non-https URL must not be consumed — returns false lets onOpenURL " +
                "pass it to other handlers. " +
                "Mutant: scheme guard missing → ftp URLs consumed."
        )
        XCTAssertEqual(coordinator.state, .idle,
                       "Spec §7.8: state must stay .idle when the URL is rejected. " +
                           "Mutant: state set to .failed → spurious error sheet.")
    }

    func test_handleIncomingURL_googleOAuthCallbackScheme_returnsFalse_stateRemainsIdle_expectedFromSpec() throws {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try XCTUnwrap(URL(string: "com.googleusercontent.apps.123456-abc:/oauth2callback"))

        let result = coordinator.handleIncoming(url: url)

        XCTAssertFalse(
            result,
            "Spec §7.8 + CLAUDE.md §5.2: the reversed-client-id scheme used by GoogleSignIn must NOT be " +
                "consumed — if true is returned, the OAuth code-exchange callback is swallowed and sign-in fails. " +
                "Mutant: parseImportToken only checks https positively; reversed-client-id scheme already returns nil."
        )
        XCTAssertEqual(coordinator.state, .idle,
                       "State must stay .idle for the Google reversed-client-id URL.")
    }

    func test_handleIncomingURL_onSuccess_stateBecomesLoading_thenPending_expectedFromSpec() async throws {
        let dish = makeMockDish(name: "Borscht")
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in [dish] }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "success-token")

        coordinator.handleIncoming(url: url)
        XCTAssertEqual(coordinator.state, .loading,
                       "State must be .loading immediately after handleIncoming before the Task completes.")

        await pollUntil(timeout: 2) {
            if case .pending = coordinator.state { return true }
            return false
        }

        if case let .pending(dishes) = coordinator.state {
            XCTAssertEqual(dishes.count, 1,
                           "Spec §7.8: .pending must carry the decoded array; mock yields 1 dish → count=1. " +
                               "Mutant: fetch result discarded → pending([]).")
            XCTAssertEqual(dishes[0].name, "Borscht",
                           "Spec §7.8: dish name must survive through the coordinator fetch path. " +
                               "Mutant: mock fetch result not forwarded to state.")
        } else {
            XCTFail("Expected state .pending after successful fetch; got \(coordinator.state)")
        }
    }

    func test_handleIncomingURL_onNotFoundError_stateIsFailed_notFound_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.notFound }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "notfound-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.notFound),
            "Spec §7.8: SharedRecipeError.notFound maps to Reason.notFound. " +
                "Hand-derived: ShareImportCoordinator.reason(for:) case .notFound, .offline → .notFound. " +
                "Mutant: notFound maps to .expired → wrong reason, no retry offered."
        )
    }

    func test_handleIncomingURL_onExpiredError_stateIsFailed_expired_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.expired }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "expired-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.expired),
            "Spec §7.8: SharedRecipeError.expired maps to Reason.expired (plan constraint 1: client-side expiry). " +
                "Mutant: expired maps to .notFound → retry offered for an expired link that can never succeed."
        )
    }

    func test_handleIncomingURL_onOfflineError_stateIsFailed_notFound_retryable_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.offline }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "offline-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.notFound),
            "Spec §7.8 + plan constraint 4 (offline race): SharedRecipeError.offline maps to Reason.notFound " +
                "(retryable). Hand-derived: reason(for:) case .notFound, .offline → .notFound. " +
                "Mutant: offline maps to .malformed → no retry offered even though reconnecting would succeed."
        )
        XCTAssertTrue(
            coordinator.isRetryable,
            "Spec §7.8: .failed(.notFound) must be retryable (isRetryable == true). " +
                "Mutant: isRetryable returns false for .notFound → retry button never shown for offline case."
        )
    }

    func test_handleIncomingURL_onUnauthenticatedError_stateIsFailed_notFound_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.unauthenticated }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "unauth-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.notFound),
            "Spec §7.8 v2.1: SharedRecipeError.unauthenticated (new in v2.1, proxy-backed repo) maps to " +
                "Reason.notFound — same bucket as .offline, both retryable. " +
                "Hand-derived: ShareImportCoordinator.reason(for:) case .notFound, .offline, .unauthenticated → .notFound. " +
                "Mutant: unauthenticated falls to default .malformed → retry button hidden, user cannot re-authenticate."
        )
        XCTAssertTrue(
            coordinator.isRetryable,
            "Spec §7.8: .failed(.notFound) must be retryable. " +
                ".unauthenticated maps to .notFound → isRetryable must be true. " +
                "Mutant: isRetryable ignores .notFound → retry never offered after auth expiry."
        )
    }

    func test_handleIncomingURL_onMalformedError_stateIsFailed_malformed_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.malformed }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "malformed-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.malformed),
            "Spec §7.8: SharedRecipeError.malformed maps to Reason.malformed. " +
                "Mutant: malformed maps to .notFound → retry offered for a corrupt payload."
        )
    }

    func test_handleIncomingURL_onInvalidPayloadError_stateIsFailed_malformed_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.invalidPayload }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "invalid-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertEqual(
            coordinator.state,
            .failed(.malformed),
            "Spec §7.8: SharedRecipeError.invalidPayload maps to Reason.malformed. " +
                "Hand-derived: reason(for:) case .malformed, .invalidPayload → .malformed. " +
                "Mutant: invalidPayload falls to generic catch → also .malformed, but explicit coverage confirms the map."
        )
    }

    func test_retry_withPendingToken_refetches_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.notFound }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL(token: "retry-token")

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        let fetchCountBeforeRetry = mock.fetchCallCount
        mock.fetchHandler = { _ in [self.makeMockDish(name: "Fetched on retry")] }
        coordinator.retry()

        await pollUntil(timeout: 2) {
            if case .pending = coordinator.state { return true }
            return false
        }

        XCTAssertGreaterThan(
            mock.fetchCallCount,
            fetchCountBeforeRetry,
            "Spec §7.8: retry() must call repository.fetch again with the pending token. " +
                "Mutant: retry() is a no-op → fetchCallCount not incremented."
        )
        if case let .pending(dishes) = coordinator.state {
            XCTAssertEqual(dishes.first?.name, "Fetched on retry",
                           "Spec §7.8: retry successfully fetches → state becomes .pending with the new result.")
        } else {
            XCTFail("Expected .pending after successful retry; got \(coordinator.state)")
        }
    }

    func test_retry_withNoPendingToken_isNoOp_expectedFromSpec() {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)

        coordinator.retry()

        XCTAssertEqual(coordinator.state, .idle,
                       "Spec §7.8: retry() with no pending token must be a safe no-op. " +
                           "Mutant: retry() crashes on nil pendingToken.")
        XCTAssertEqual(mock.fetchCallCount, 0,
                       "Spec §7.8: no fetch must be triggered when there is no pending token. " +
                           "Mutant: retry() calls fetch with '' → Firestore fetch with empty id.")
    }

    func test_clear_fromPending_resetsToIdle_expectedFromSpec() async throws {
        let dish = makeMockDish()
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in [dish] }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .pending = coordinator.state { return true }
            return false
        }

        coordinator.clear()

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: clear() must reset state to .idle so the import sheet can be dismissed. " +
                "Mutant: clear() is a no-op → state stays .pending, import sheet re-presented on next render."
        )
    }

    func test_clear_fromFailed_resetsToIdle_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.notFound }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        coordinator.clear()

        XCTAssertEqual(
            coordinator.state,
            .idle,
            "Spec §7.8: clear() must work from .failed state as well as .pending. " +
                "Mutant: clear() only handles .pending → .failed state persists."
        )
    }

    func test_hasPendingImport_idle_isFalse_expectedFromSpec() {
        let coordinator = ShareImportCoordinator(repository: MockSharedRecipeRepository())

        XCTAssertFalse(coordinator.hasPendingImport,
                       "Spec §7.8: hasPendingImport must be false when state == .idle. " +
                           "Mutant: hasPendingImport always returns true → import sheet shown on launch.")
    }

    func test_hasPendingImport_loading_isTrue_expectedFromSpec() throws {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)

        XCTAssertTrue(coordinator.hasPendingImport,
                      "Spec §7.8: hasPendingImport must be true when state == .loading. " +
                          "Mutant: hasPendingImport checks only .pending → false during loading, import UI not shown.")
    }

    func test_hasPendingImport_failed_isTrue_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.expired }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertTrue(coordinator.hasPendingImport,
                      "Spec §7.8: hasPendingImport must be true when state == .failed. " +
                          "Mutant: hasPendingImport returns false on .failed → error sheet dismissed silently.")
    }

    func test_isRetryable_expiredFailure_isFalse_expectedFromSpec() async throws {
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in throw SharedRecipeError.expired }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .failed = coordinator.state { return true }
            return false
        }

        XCTAssertFalse(
            coordinator.isRetryable,
            "Spec §7.8: .failed(.expired) must NOT be retryable. " +
                "Hand-derived: isRetryable = (state == .failed(.notFound)). .expired != .notFound → false. " +
                "Mutant: isRetryable returns true for any .failed → retry shown for expired links that can never succeed."
        )
    }

    func test_pendingToken_setOnHandleIncomingURL_expectedFromSpec() throws {
        let mock = MockSharedRecipeRepository()
        let coordinator = ShareImportCoordinator(repository: mock)
        let token = "specific-token-123"
        let url = try makeValidImportURL(token: token)

        coordinator.handleIncoming(url: url)

        XCTAssertEqual(
            coordinator.pendingToken,
            token,
            "Spec §7.8: pendingToken must be set to the extracted token so retry() can reuse it. " +
                "Mutant: pendingToken not set → retry() finds nil, is a no-op after a valid fetch attempt."
        )
    }

    func test_pendingToken_clearedOnClear_expectedFromSpec() async throws {
        let dish = makeMockDish()
        let mock = MockSharedRecipeRepository()
        mock.fetchHandler = { _ in [dish] }
        let coordinator = ShareImportCoordinator(repository: mock)
        let url = try makeValidImportURL()

        coordinator.handleIncoming(url: url)
        await pollUntil(timeout: 2) {
            if case .pending = coordinator.state { return true }
            return false
        }

        coordinator.clear()

        XCTAssertNil(
            coordinator.pendingToken,
            "Spec §7.8: clear() must nil out pendingToken so a subsequent retry() is correctly a no-op. " +
                "Mutant: clear() only resets state → stale token can trigger an unexpected re-fetch."
        )
    }
}
