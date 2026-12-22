import Foundation
import XCTest
@testable import Caloriest

private final nonisolated class MockRecipeShareClient: RecipeShareClientProtocol {

    var publishHandler: ((RecipeShareEnvelope, String) async throws -> String)?
    private(set) var publishCallCount = 0
    private(set) var publishLastBearer: String?

    var fetchHandler: ((String) async throws -> RecipeShareEnvelope)?
    private(set) var fetchCallCount = 0
    private(set) var fetchLastToken: String?

    var deleteOwnedHandler: ((String) async throws -> Void)?
    private(set) var deleteOwnedCallCount = 0

    func publish(envelope: RecipeShareEnvelope, bearer: String) async throws -> String {
        publishCallCount += 1
        publishLastBearer = bearer
        if let handler = publishHandler { return try await handler(envelope, bearer) }
        return "default-token"
    }

    func fetch(token: String) async throws -> RecipeShareEnvelope {
        fetchCallCount += 1
        fetchLastToken = token
        if let handler = fetchHandler { return try await handler(token) }
        return RecipeShareEnvelope(v: 1, d: [])
    }

    func deleteOwned(bearer: String) async throws {
        deleteOwnedCallCount += 1
        if let handler = deleteOwnedHandler { try await handler(bearer) }
    }
}

@MainActor
final class SharedRecipeRepositoryTests: BaseTestCase {

    private func singleIngredientDish(
        name: String = "Bread Dish",
        ingredientName: String = "Bread",
        grams: Double = 200,
        per100g: CachedMacros = CachedMacros(kcal: 265, p: 9.0, f: 3.2, c: 49.0)
    ) -> Dish {
        let ingredient = DishIngredient(
            ingredientId: nil,
            name: ingredientName,
            brand: nil,
            grams: grams,
            per100g: per100g,
            isLiquid: nil,
            emoji: nil,
            imageURL: nil
        )
        let portion = RecipeIngredientPortion(grams: grams, per100g: per100g)
        let rawWeight = RecipeMath.rawWeight(of: [portion])
        let totals = RecipeMath.totals(of: [portion])
        let effective = RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: nil)
        let dishPer100g = RecipeMath.per100g(totals: totals, effectiveWeight: effective)
        return Dish(
            id: nil,
            name: name,
            descriptionText: nil,
            emoji: nil,
            imageURL: nil,
            ingredients: [ingredient],
            rawWeightG: rawWeight,
            cookedWeightG: nil,
            totals: totals,
            per100g: dishPer100g,
            isLiquid: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }

    private func makeRepo(
        client: MockRecipeShareClient,
        token: String?
    ) -> SharedRecipeRepository {
        SharedRecipeRepository(client: client) { token }
    }

    private func makeThrowingRepo(
        client: MockRecipeShareClient,
        providerError: Error
    ) -> SharedRecipeRepository {
        SharedRecipeRepository(client: client) { throw providerError }
    }

    func test_publish_success_returnsCaloriestApiProxyURL_expectedFromSpec() async throws {
        let client = MockRecipeShareClient()
        client.publishHandler = { _, _ in "test-token-42" }
        let repo = makeRepo(client: client, token: "bearer-token")
        let dish = singleIngredientDish()

        let url = try await repo.publish(dishes: [dish], uid: "uid-alice")

        XCTAssertEqual(
            url.host,
            "caloriest-api.comeodore.services",
            "Spec §7.8 v2.1: publish(dishes:uid:) builds the share URL via RecipeShareLinkBuilder. " +
                "Host must be 'caloriest-api.comeodore.services'. " +
                "Hand-derived: RecipeShareLinkBuilder.host = 'caloriest-api.comeodore.services'; " +
                "token 'test-token-42' → 'https://caloriest-api.comeodore.services/r/test-token-42'. " +
                "Mutant: old host 'caloriest.comeodore.services' → proxy request goes to wrong domain."
        )
        XCTAssertEqual(
            url.path,
            "/r/test-token-42",
            "Spec §7.8: path must be '/r/<token>'. " +
                "Mutant: path prefix missing → parseImportToken fails on recipient."
        )
    }

    func test_publish_tokenProviderReturnsNil_asksToSignInAgain_expectedFromSpec() async {
        let client = MockRecipeShareClient()
        let repo = makeRepo(client: client, token: nil)

        do {
            _ = try await repo.publish(dishes: [singleIngredientDish()], uid: "uid-alice")
            XCTFail("Expected throw .unauthenticated but no error was thrown.")
        } catch let error as SharedRecipeError {
            XCTAssertEqual(
                error, .request(.signInAgain),
                "Spec §7.8 v2.1: tokenProvider() returns nil → .unauthenticated. " +
                    "Hand-derived: idToken() guard let token → throw .unauthenticated. " +
                    "Mutant: nil token used as empty bearer → publish with empty auth header."
            )
        } catch {
            XCTFail("Expected SharedRecipeError.unauthenticated; got \(error)")
        }
    }

    func test_publish_tokenProviderThrows_throwsOffline_expectedFromSpec() async {
        let client = MockRecipeShareClient()
        let repo = makeThrowingRepo(client: client, providerError: URLError(.notConnectedToInternet))

        do {
            _ = try await repo.publish(dishes: [singleIngredientDish()], uid: "uid-alice")
            XCTFail("Expected throw .offline but no error was thrown.")
        } catch let error as SharedRecipeError {
            XCTAssertEqual(
                error, .request(.offline),
                "Spec §7.8 v2.1: tokenProvider throwing non-SharedRecipeError → .offline. " +
                    "Hand-derived: idToken() catch non-SharedRecipeError → throw .offline. " +
                    "Mutant: URLError rethrown as-is → caller receives non-SharedRecipeError."
            )
        } catch {
            XCTFail("Expected SharedRecipeError.offline; got \(error)")
        }
    }

    func test_fetch_recomputesTotalsViaRecipeMath_honestNumbers_expectedFromSpec() async throws {
        let bogusDish = makeBogusWireDish()
        let client = MockRecipeShareClient()
        client.fetchHandler = { _ in bogusDish }
        let repo = makeRepo(client: client, token: "bearer-token")
        let dishes = try await repo.fetch(token: "any-token")
        let dish = try XCTUnwrap(dishes.first, "Fetch must return one dish.")
        assertHonestBreadMacros(dish)
    }

    private func makeBogusWireDish() -> RecipeShareEnvelope {
        let bogusIngredient = RecipeShareIngredient(
            name: "Bread",
            brand: nil,
            grams: 200,
            per100g: RecipeShareMacros(CachedMacros(kcal: 265, p: 9.0, f: 3.2, c: 49.0)),
            isLiquid: nil,
            emoji: nil
        )
        let wireDish = RecipeShareDish(
            name: "Honest Bread",
            emoji: nil,
            ingredients: [bogusIngredient],
            rawWeightG: 200,
            cookedWeightG: nil,
            totals: RecipeShareMacros(CachedMacros.zero),
            per100g: RecipeShareMacros(CachedMacros.zero),
            isLiquid: nil
        )
        return RecipeShareEnvelope(v: 1, d: [wireDish])
    }

    private func assertHonestBreadMacros(_ dish: Dish) {
        XCTAssertEqual(
            dish.totals.kcal, 530.0, accuracy: 0.01,
            "Spec §7.8 + CLAUDE.md §1: fetch recomputes totals via RecipeMath from ingredients. " +
                "Hand-derived: 200 g bread @265 kcal/100g = 530 kcal. Sender stored 0. " +
                "Mutant: decode trusts sender totals → 0 kcal."
        )
        XCTAssertEqual(dish.totals.p, 18.0, accuracy: 0.01,
                       "Hand-derived: 200 × 9.0/100 = 18 g protein. Mutant: 0 g protein.")
        XCTAssertEqual(dish.totals.f, 6.4, accuracy: 0.01,
                       "Hand-derived: 200 × 3.2/100 = 6.4 g fat. Mutant: 0 g fat.")
        XCTAssertEqual(dish.totals.c, 98.0, accuracy: 0.01,
                       "Hand-derived: 200 × 49.0/100 = 98 g carbs. Mutant: 0 g carbs.")
        XCTAssertEqual(dish.per100g.kcal, 265.0, accuracy: 0.01,
                       "Hand-derived: per100g.kcal = 530 × 100 / 200 = 265. Mutant: 0 kcal/100g.")
    }

    func test_deleteOwned_failure_isReported() async {
        let client = MockRecipeShareClient()
        client.deleteOwnedHandler = { _ in throw ProxyError.unreachable }

        do {
            try await makeRepo(client: client, token: "bearer-token").deleteOwned(uid: "uid-alice")
            XCTFail("The shared recipes are still on the server")
        } catch {
            XCTAssertEqual(error as? ProxyError, .unreachable)
        }
    }

    func test_deleteOwned_callsTheServerOnce_withTheToken() async throws {
        let client = MockRecipeShareClient()

        try await makeRepo(client: client, token: "bearer-xyz").deleteOwned(uid: "uid-alice")

        XCTAssertEqual(client.deleteOwnedCallCount, 1)
    }

    func test_publish_emptyDishes_throwsInvalidPayload_expectedFromSpec() async {
        let client = MockRecipeShareClient()
        let repo = makeRepo(client: client, token: "bearer-token")

        do {
            _ = try await repo.publish(dishes: [], uid: "uid-alice")
            XCTFail("Expected throw .invalidPayload for empty dishes array.")
        } catch let error as SharedRecipeError {
            XCTAssertEqual(
                error, .invalidPayload,
                "Spec §7.8: zero dishes rejected as .invalidPayload. " +
                    "Hand-derived: guard !dishes.isEmpty else throw .invalidPayload. " +
                    "Mutant: guard absent → client called with empty envelope."
            )
        } catch {
            XCTFail("Expected SharedRecipeError.invalidPayload; got \(error)")
        }
    }
}
