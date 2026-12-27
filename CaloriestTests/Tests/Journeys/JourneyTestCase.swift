import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
class JourneyTestCase: LocalStoreTestCase {

    struct Phone {
        let data: LocalData
        let sync: SyncScheduler
    }

    let server = FakeServer()
    private(set) var today = CalendarDay.today()
    private var schedulers: [SyncScheduler] = []

    var yesterday: Caloriest.CalendarDay {
        today.adding(days: -1)
    }

    override func setUp() {
        super.setUp()
        today = CalendarDay.today()
        WriteFailureCenter.shared.dismiss()
        server.serve()
    }

    override func tearDown() {
        schedulers.forEach { $0.stop() }
        schedulers = []
        WriteFailureCenter.shared.dismiss()
        super.tearDown()
    }

    func signedInPhone() async throws -> Phone {
        let data = try await makeData(started: false)
        let result = await AccountSession(data: data).signIn(with: .ofAnna)
        XCTAssertEqual(result, .signedIn(uid: server.uid), "The fixture: the server accepted the sign-in.")
        return await startSync(of: data)
    }

    func startSync(of data: LocalData) async -> Phone {
        let sync = SyncScheduler(data: data)
        schedulers.append(sync)
        sync.start()
        await pollUntil(timeout: 10) { await (try? data.store.read(.syncState()))?.epoch != nil }
        return Phone(data: data, sync: sync)
    }

    func waitUntilNothingWaits(on data: LocalData, file: StaticString = #filePath, line: UInt = #line) async {
        await pollUntil(timeout: 10, file: file, line: line) { await data.value(.unsentChanges) == 0 }
    }

    func onboardAMan(on day: Caloriest.CalendarDay, in data: LocalData) async throws {
        let draft = OnboardingDraftViewModel()
        draft.sex = .male
        draft.dateOfBirth = try TestDates.dateOfBirth(age: 30)
        draft.heightCm = 180
        draft.currentKg = 80
        draft.activity = .moderate
        draft.goal = .lose
        draft.targetKg = 75
        draft.paceFraction = 0.15
        try await ProfileRepository(data: data).commitOnboarding(
            uid: uid,
            displayName: nil,
            profile: PrivateProfile(from: draft, displayName: nil),
            currentWeightKg: 80,
            today: day
        )
    }

    func ownProduct(_ name: String, per100g: CachedMacros, in data: LocalData) async throws -> Food {
        try await FoodRepository(data: data).saveCustomFood(
            .makeMock(name: name, brand: nil, per100g: per100g, defaultServingG: nil),
            uid: uid
        )
        return try await unwrapped(data.value(.libraryFoods).first { $0.name == name })
    }

    func cartItem(_ food: Food) throws -> CartItem {
        try SavedProduct(foodId: unwrapped(food.id), food: food).cartItem
    }

    func add(
        _ picked: [(item: CartItem, grams: String)],
        to meal: Caloriest.Meal,
        on day: Caloriest.CalendarDay,
        in data: LocalData,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let cart = CartCommitViewModel(
            items: picked.map(\.item),
            meal: meal,
            day: day,
            foodRepository: FoodRepository(data: data)
        )
        for (item, grams) in picked {
            cart.setGramsText(item, raw: grams)
        }
        let isAdded = await cart.commit(uid: uid)
        XCTAssertTrue(isAdded, "The add button of the cart works.", file: file, line: line)
    }

    func builder(of recipe: Dish? = nil, in data: LocalData) -> RecipeDraftViewModel {
        let recipes = DishRepository(data: data)
        let photos = MockRecipeImageRepository()
        guard let recipe else { return RecipeDraftViewModel(dishRepository: recipes, imageRepository: photos) }
        return RecipeDraftViewModel(dish: recipe, dishRepository: recipes, imageRepository: photos)
    }

    func saveRecipe(
        _ name: String,
        of products: [(food: Food, grams: String)],
        cookedWeight: String = "",
        in data: LocalData
    ) async throws -> Dish {
        let builder = builder(in: data)
        builder.name = name
        builder.appendIngredients(products.map { Ingredient(food: $0.food) })
        for (row, product) in zip(builder.rows, products) {
            builder.setGrams(rowId: row.rowId, text: product.grams)
        }
        builder.setCookedText(cookedWeight)
        let isSaved = await builder.save(uid: uid, history: [])
        XCTAssertTrue(isSaved, "The fixture: the recipe is complete, so it is saved.")
        return try await unwrapped(data.value(.recipes).first { $0.name == name })
    }

    func entries(on day: Caloriest.CalendarDay, in data: LocalData) async -> [Caloriest.DiaryEntry] {
        await data.value(.day(day))
    }

    func remainingKcal(on day: Caloriest.CalendarDay, in data: LocalData) async throws -> Double {
        let profile = try await unwrapped(data.value(.profile))
        let target = await day < today
            ? profile.targetHistory?.target(on: day)
            : profile.target(weightKg: data.value(.latestWeight)?.kg, on: day)
        let eaten = await DailyTotals.from(entries: entries(on: day, in: data)).consumedKcal
        return try DayBalance(eaten: eaten, goal: Double(unwrapped(target).kcal)).remaining
    }
}
