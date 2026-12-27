import SwiftUI
import XCTest
@testable import Caloriest

final class AddFoodSnapshotTests: SnapshotTestCase {

    func test_amountOfAProductWithAServing_startsTheChipsWithTheServing() async throws {
        try await seed(.full)
        let foods = await LocalData.shared.value(.libraryFoods)
        let oats = try XCTUnwrap(foods.first { $0.name == "Вівсяні пластівці" })
        let item = try SavedProduct(foodId: XCTUnwrap(oats.id), food: oats).cartItem(lastLoggedGrams: 90)
        let amount = AmountOneView(item: item, meal: .lunch, uid: uid, day: .today(), route: .constant([])) {}

        try await expectSnapshot(
            ofSheet: NavigationStack { amount },
            over: MainTabView(uid: uid),
            named: "amount-with-serving"
        )
    }

    func test_onlineResults_standUnderTheGeminiButtonThatWaitsForATap() async throws {
        try await seed(.full)
        let shops = MockFoodSearchClient()
        shops.searchHandler = { _, _ in Self.oatsInTheShops }
        let own = await OwnProducts(foods: LocalData.shared.value(.libraryFoods))
        let search = OnlineSearchScreen(
            engine: FoodSearchEngine(seed: "вівсяні"),
            client: shops,
            resolvingSlug: nil,
            pickFailure: nil,
            isOwnProduct: { own.match(barcode: $0.barcode, slug: $0.slug) != nil },
            onBack: {},
            onCreateProduct: { _ in },
            onPick: { _ in },
            onPickEstimate: { _ in }
        )

        try await expectSnapshot(ofSheet: NavigationStack { search }, over: MainTabView(uid: uid), named: "online-results")
    }

    private static let oatsInTheShops = [
        hit("zakaz:oats", "Вівсяні пластівці", brand: "Axa", kcal: 366, packageG: 500),
        hit(
            "silpo:oats-long",
            "Пластівці вівсяні «Геркулес» цільнозернові з висівками та насінням льону",
            brand: "Жменька",
            kcal: 352.5,
            packageG: 800
        ),
        hit("zakaz:oat-drink", "Напій вівсяний 1,5%", brand: "Vega Milk", kcal: 46, packageG: 950, isLiquid: true),
        hit("silpo:oat-cookies", "Oat cookies", brand: nil, kcal: 437, packageG: nil)
    ]

    private static func hit(
        _ slug: String,
        _ name: String,
        brand: String?,
        kcal: Double,
        packageG: Double?,
        isLiquid: Bool = false
    ) -> FoodSearchHit {
        var hit = MockFoodSearchClient.makeHit(slug: slug, name: name, brand: brand, kcal100: kcal, isLiquid: isLiquid)
        hit.packageG = packageG
        return hit
    }
}
