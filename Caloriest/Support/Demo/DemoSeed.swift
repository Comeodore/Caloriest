#if DEBUG
import CaloriestStore
import Foundation

nonisolated enum DemoSeed {

    private struct Product {
        let id: String
        let name: String
        var brand: String?
        let kcal: Double
        let protein: Double
        let fat: Double
        let carbs: Double
        var serving: Double?
        var package: Double?
        var isLiquid = false

        var per100g: CachedMacros {
            CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs)
        }

        var grams: Double {
            serving ?? (isLiquid ? 10 : 180)
        }

        var newProduct: NewProduct {
            NewProduct(
                name: name,
                brand: brand,
                source: .zakaz,
                slug: "zakaz:\(id)",
                imageURL: nil,
                barcode: nil,
                isLiquid: isLiquid,
                per100g: per100g,
                servingG: serving,
                packageG: package
            )
        }
    }

    private struct Component {
        let name: String
        let grams: Double
        let per100g: CachedMacros

        init(_ name: String, grams: Double, kcal: Double, protein: Double, fat: Double, carbs: Double) {
            self.name = name
            self.grams = grams
            per100g = CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs)
        }

        var ingredient: RecipeDraft.Ingredient {
            let product = NewProduct(
                name: name,
                brand: nil,
                source: .zakaz,
                slug: nil,
                imageURL: nil,
                barcode: nil,
                isLiquid: false,
                per100g: per100g,
                servingG: nil,
                packageG: nil
            )
            return RecipeDraft.Ingredient(item: .newProduct(product), grams: grams)
        }
    }

    private static let products: [Product] = [
        Product(id: "oats", name: "Вівсяні пластівці", brand: "Axa", kcal: 366, protein: 12, fat: 6.5, carbs: 62, serving: 60, package: 500),
        Product(id: "milk", name: "Молоко 2,5%", brand: "Яготинське", kcal: 53, protein: 2.9, fat: 2.5, carbs: 4.7, serving: 200, isLiquid: true),
        Product(id: "banana", name: "Banana", kcal: 89, protein: 1.1, fat: 0.3, carbs: 23, serving: 120),
        Product(id: "chicken", name: "Chicken breast", kcal: 165, protein: 31, fat: 3.6, carbs: 0),
        Product(id: "buckwheat", name: "Гречка", brand: "Жменька", kcal: 343, protein: 13, fat: 3.4, carbs: 71, serving: 80),
        Product(id: "yoghurt", name: "Йогурт грецький", brand: "Молокія", kcal: 97, protein: 9, fat: 5, carbs: 4, serving: 150, package: 350),
        Product(id: "oil", name: "Олія оливкова", brand: "Monini", kcal: 884, protein: 0, fat: 100, carbs: 0, isLiquid: true),
        Product(id: "cookies", name: "Печиво бабусине", kcal: 450, protein: 0, fat: 0, carbs: 0, serving: 30)
    ]

    private static let longProducts: [Product] = (0..<60).map { index in
        Product(
            id: "long\(index)",
            name: "Сирок глазурований ванільний з начинкою «Варене згущене молоко» 23% преміум \(index + 1)",
            brand: "Товариство з обмеженою відповідальністю Молочний Дім",
            kcal: 412.5,
            protein: 8.35,
            fat: 27.75,
            carbs: 33.9,
            serving: 36
        )
    }

    private static let meals: [Meal] = [.breakfast, .breakfast, .breakfast, .lunch, .lunch, .snacks, .dinner]

    private static let soup: [Component] = [
        Component("Курка", grams: 700, kcal: 190, protein: 20, fat: 12, carbs: 0),
        Component("Картопля", grams: 600, kcal: 77, protein: 2, fat: 0.1, carbs: 17),
        Component("Вермішель", grams: 500, kcal: 350, protein: 12, fat: 1.5, carbs: 71)
    ]

    private static let omelette: [Component] = [
        Component("Яйце", grams: 120, kcal: 155, protein: 13, fat: 11, carbs: 1.1),
        Component("Молоко 2,5%", grams: 50, kcal: 53, protein: 2.9, fat: 2.5, carbs: 4.7)
    ]

    private static let potatoPancakes: [Component] = [
        Component("Картопля", grams: 800, kcal: 77, protein: 2, fat: 0.1, carbs: 17),
        Component("Олія", grams: 40, kcal: 884, protein: 0, fat: 100, carbs: 0)
    ]

    private static let measurements: [(daysBack: Int, values: [MeasurementKind: Double])] = [
        (118, [
            .neck: 40.2, .shoulders: 122.5, .chest: 107, .waist: 98.5, .hips: 106,
            .bicepsLeft: 35.2, .bicepsRight: 35.8, .forearmLeft: 29.4, .forearmRight: 29.9, .wristLeft: 17.4, .wristRight: 17.6,
            .thighLeft: 60.5, .thighRight: 61.2, .calfLeft: 39.1, .calfRight: 39.4
        ]),
        (89, [.chest: 106.2, .waist: 96.8, .hips: 105.1]),
        (61, [.neck: 39.6, .chest: 105.4, .waist: 95.1, .hips: 104.3, .bicepsRight: 35.9, .thighRight: 60.1]),
        (40, [.waist: 93.9]),
        (26, [
            .shoulders: 121.6, .chest: 104.5, .waist: 92.6, .hips: 103.2,
            .bicepsLeft: 35.3, .bicepsRight: 36.1, .thighLeft: 59, .thighRight: 59.6, .calfRight: 39
        ]),
        (9, [.neck: 39.1, .waist: 91.2, .hips: 102.4]),
        (2, [
            .chest: 103.8, .waist: 90.7, .hips: 102.1, .bicepsLeft: 35.6, .bicepsRight: 36.3,
            .forearmRight: 30.1, .thighLeft: 58.4, .thighRight: 58.9, .calfLeft: 38.6, .calfRight: 38.8
        ])
    ]

    private static let potTotals = CachedMacros(kcal: 3542.0, p: 212.0, f: 92.1, c: 457.0)

    static func write(_ scenario: DemoMode.Scenario, into store: Store) async throws {
        guard scenario != .new, scenario != .signedOut else { return }
        defer { DemoMode.pinStoreClock(to: nil) }
        try await writeProfile(scenario, into: store)
        try await writeWeights(into: store)
        try await writeMeasurements(into: store)
        let library = scenario == .long ? products + longProducts : products
        DemoMode.pinStoreClock(to: noon(daysBack: 50))
        var ids: [String: UUID] = [:]
        for product in library {
            ids[product.id] = try await store.saveProduct(product.newProduct)
        }
        try await writeDiary(of: scenario == .long ? longProducts : products, ids: ids, into: store)
        let soupId = try await writeRecipes(scenario, into: store)
        let potDay = scenario == .over ? 0 : 1
        DemoMode.pinStoreClock(to: noon(daysBack: potDay).addingTimeInterval(50))
        try await store.commitCart(
            [CartLine(item: .recipe(soupId), grams: 1800, nutrition: potTotals.nutrition)],
            to: .dinner,
            on: day(daysBack: potDay)
        )
    }

    private static func writeProfile(_ scenario: DemoMode.Scenario, into store: Store) async throws {
        let profile = Profile(
            displayName: scenario == .long ? "Олександра-Вікторія Нечуй-Левицька" : "Demo",
            sex: .male,
            dateOfBirth: CaloriestStore.CalendarDay(year: 1993, month: 1, day: 1),
            heightCm: 180,
            activity: .moderate,
            goal: .lose,
            targetWeightKg: scenario == .reached ? 85 : 78,
            pacePercent: 15
        )
        let startKg = weight(daysBack: 39)
        DemoMode.pinStoreClock(to: noon(daysBack: 60))
        try await store.finishOnboarding(
            profile,
            weightKg: startKg,
            target: DayTarget.calculated(kcal: 2800).row,
            today: day(daysBack: 39)
        )
        let calculated = CalculatedTarget(kcal: 2410, forKg: startKg, isRaisedToFloor: false)
        try await store.setCalculatedTarget(calculated.row, today: day(daysBack: 3))
    }

    private static func writeWeights(into store: Store) async throws {
        for daysBack in 1..<120 where daysBack % 3 != 1 {
            DemoMode.pinStoreClock(to: noon(daysBack: daysBack))
            try await store.saveWeight(weight(daysBack: daysBack), on: day(daysBack: daysBack))
        }
    }

    private static func writeMeasurements(into store: Store) async throws {
        for (daysBack, values) in measurements {
            DemoMode.pinStoreClock(to: noon(daysBack: daysBack))
            let record = BodyMeasurements(day: CalendarDay.today().adding(days: -daysBack), values: values)
            try await store.saveMeasurements(record.row)
        }
    }

    private static func weight(daysBack: Int) -> Double {
        let wobble = [0.3, -0.2, 0.1, -0.35, 0.2][daysBack % 5]
        return ((84.0 + Double(daysBack) * 0.05 + wobble) * 10).rounded() / 10
    }

    private static func writeDiary(of library: [Product], ids: [String: UUID], into store: Store) async throws {
        for daysBack in 0..<40 {
            var run: (meal: Meal, first: Int, lines: [CartLine])?
            for (index, product) in library.enumerated() where (index + daysBack) % 4 != 3 {
                guard let id = ids[product.id] else { continue }
                let meal = meals[index % meals.count]
                let line = CartLine(
                    item: .product(id),
                    grams: product.grams,
                    nutrition: product.per100g.nutrition.scaled(by: product.grams / 100)
                )
                if let open = run, open.meal != meal {
                    try await commit(open, daysBack: daysBack, into: store)
                    run = nil
                }
                run = (meal, run?.first ?? index, (run?.lines ?? []) + [line])
            }
            if let run {
                try await commit(run, daysBack: daysBack, into: store)
            }
        }
    }

    private static func commit(
        _ run: (meal: Meal, first: Int, lines: [CartLine]),
        daysBack: Int,
        into store: Store
    ) async throws {
        DemoMode.pinStoreClock(to: noon(daysBack: daysBack).addingTimeInterval(Double(run.first)))
        try await store.commitCart(run.lines, to: run.meal.row, on: day(daysBack: daysBack))
    }

    private static func writeRecipes(_ scenario: DemoMode.Scenario, into store: Store) async throws -> UUID {
        DemoMode.pinStoreClock(to: noon(daysBack: 9))
        let soupId = try await store.saveRecipe(
            RecipeDraft(name: "Недільний суп", ingredients: soup.map(\.ingredient))
        )
        DemoMode.pinStoreClock(to: noon(daysBack: 5))
        try await store.saveRecipe(RecipeDraft(
            name: "Omelette",
            description: "Two eggs, a splash of milk, low heat, five minutes under a lid.",
            cookedWeightG: 150,
            ingredients: omelette.map(\.ingredient)
        ))
        DemoMode.pinStoreClock(to: noon(daysBack: 7))
        let pancakes = try await store.saveRecipe(RecipeDraft(
            name: "Деруни",
            description: "Натерти, відтиснути, смажити до золотого.",
            cookedWeightG: 700,
            ingredients: potatoPancakes.map(\.ingredient)
        ))
        try await store.receiveWithoutServer(pancakes, from: "Anna")
        guard scenario == .long else { return soupId }
        let many = (0..<40).map {
            Component(
                "Дуже довга назва інгредієнта з торговою маркою номер \($0 + 1)",
                grams: 125, kcal: 210, protein: 9, fat: 8, carbs: 25
            ).ingredient
        }
        DemoMode.pinStoreClock(to: noon(daysBack: 20))
        for index in 0..<20 {
            try await store.saveRecipe(RecipeDraft(
                name: "Святкова запіканка з індичкою, броколі, вершками та трьома видами сиру за бабусиним рецептом \(index + 1)",
                description: String(repeating: "Наріжте, змішайте, запікайте сорок хвилин. ", count: 40),
                ingredients: many
            ))
        }
        return soupId
    }

    private static func noon(daysBack: Int) -> Date {
        let today = CalendarDay.today()
        let calendar = AppCalendar.shared
        let base = calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day, hour: 12)) ?? AppClock.now()
        return calendar.date(byAdding: .day, value: -daysBack, to: base) ?? base
    }

    private static func day(daysBack: Int) -> CaloriestStore.CalendarDay {
        CalendarDay.today().adding(days: -daysBack).row
    }
}
#endif
