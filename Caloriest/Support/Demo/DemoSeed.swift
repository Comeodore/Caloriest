#if DEBUG
@preconcurrency import FirebaseFirestore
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
        let emoji: String
        var isLiquid = false

        func macros(grams: Double) -> [String: Any] {
            let share = grams / 100
            return ["kcal": kcal * share, "p": protein * share, "f": fat * share, "c": carbs * share]
        }
    }

    private static let products: [Product] = [
        Product(id: "oats", name: "Вівсяні пластівці", brand: "Axa", kcal: 366, protein: 12, fat: 6.5, carbs: 62, serving: 60, package: 500, emoji: "🥣"),
        Product(id: "milk", name: "Молоко 2,5%", brand: "Яготинське", kcal: 53, protein: 2.9, fat: 2.5, carbs: 4.7, serving: 200, emoji: "🥛", isLiquid: true),
        Product(id: "banana", name: "Banana", kcal: 89, protein: 1.1, fat: 0.3, carbs: 23, serving: 120, emoji: "🍌"),
        Product(id: "chicken", name: "Chicken breast", kcal: 165, protein: 31, fat: 3.6, carbs: 0, emoji: "🍗"),
        Product(id: "buckwheat", name: "Гречка", brand: "Жменька", kcal: 343, protein: 13, fat: 3.4, carbs: 71, serving: 80, emoji: "🌾"),
        Product(id: "yoghurt", name: "Йогурт грецький", brand: "Молокія", kcal: 97, protein: 9, fat: 5, carbs: 4, serving: 150, package: 350, emoji: "🫐"),
        Product(id: "oil", name: "Олія оливкова", brand: "Monini", kcal: 884, protein: 0, fat: 100, carbs: 0, emoji: "🫒", isLiquid: true),
        Product(id: "cookies", name: "Печиво бабусине", kcal: 450, protein: 0, fat: 0, carbs: 0, serving: 30, emoji: "🍪")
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
            serving: 36,
            emoji: "🧀"
        )
    }

    private static let meals = ["breakfast", "breakfast", "breakfast", "lunch", "lunch", "other", "dinner"]

    static func write(_ scenario: DemoMode.Scenario, uid: String, db: Firestore) {
        guard scenario != .new, scenario != .signedOut else { return }
        let user = FirestorePaths.userDoc(db, uid)
        writeProfile(user, scenario: scenario)
        writeWeights(user)
        let library = scenario == .long ? products + longProducts : products
        for product in library {
            user.collection("foods").document(product.id).setData(food(product))
        }
        writeDiary(user, library: scenario == .long ? longProducts : products, scenario: scenario)
        writeDishes(user, scenario: scenario)
    }

    private static func writeProfile(_ user: DocumentReference, scenario: DemoMode.Scenario) {
        user.setData([
            "displayName": scenario == .long ? "Олександра-Вікторія Нечуй-Левицька" : "Demo",
            "profileComplete": true,
            "createdAt": Timestamp(date: noon(daysBack: 60)),
            "updatedAt": Timestamp(date: noon(daysBack: 60))
        ])
        user.collection("private").document("profile").setData([
            "sex": "male",
            "dateOfBirth": Timestamp(date: Date(timeIntervalSince1970: 725_846_400)),
            "heightCm": 180.0,
            "activity": "moderate",
            "goal": "lose",
            "targetKg": scenario == .reached ? 85.0 : 78.0,
            "deficitPct": -0.15,
            "macroSplit": ["p": 0.3, "f": 0.3, "c": 0.4],
            "targetHistory": [day(daysBack: 40): DayTarget.calculated(kcal: 2800).firestoreMap, day(daysBack: 3): DayTarget.calculated(kcal: 2380).firestoreMap],
            "updatedAt": Timestamp(date: noon(daysBack: 60))
        ])
    }

    private static func writeWeights(_ user: DocumentReference) {
        for daysBack in 1..<120 where daysBack % 3 != 1 {
            let wobble = [0.3, -0.2, 0.1, -0.35, 0.2][daysBack % 5]
            user.collection("weights").document(day(daysBack: daysBack)).setData([
                "kg": ((84.0 + Double(daysBack) * 0.05 + wobble) * 10).rounded() / 10,
                "updatedAt": Timestamp(date: noon(daysBack: daysBack))
            ])
        }
    }

    private static func writeDiary(_ user: DocumentReference, library: [Product], scenario: DemoMode.Scenario) {
        for daysBack in 0..<40 {
            for (index, product) in library.enumerated() where (index + daysBack) % 4 != 3 {
                let grams = product.serving ?? (product.isLiquid ? 10 : 180)
                user.collection("diary").document("d\(daysBack)-\(index)").setData(
                    entry(product, grams: grams, meal: meals[index % meals.count], daysBack: daysBack, order: index)
                )
            }
        }
        let potDay = scenario == .over ? 0 : 1
        var pot: [String: Any] = [
            "day": day(daysBack: potDay), "meal": "dinner", "dishId": "dishes/soup", "grams": 1800.0,
            "cachedMacros": potTotals, "name": "Недільний суп", "emoji": "🍲"
        ]
        pot["createdAt"] = Timestamp(date: noon(daysBack: potDay).addingTimeInterval(50))
        pot["updatedAt"] = pot["createdAt"]
        user.collection("diary").document("pot").setData(pot)
    }

    private static let potTotals: [String: Any] = ["kcal": 3542.0, "p": 212.0, "f": 92.1, "c": 457.0]

    private static func writeDishes(_ user: DocumentReference, scenario: DemoMode.Scenario) {
        let soup: [[String: Any]] = [
            ingredient("Курка", grams: 700, kcal: 190, protein: 20, fat: 12, carbs: 0, emoji: "🍗"),
            ingredient("Картопля", grams: 600, kcal: 77, protein: 2, fat: 0.1, carbs: 17, emoji: "🥔"),
            ingredient("Вермішель", grams: 500, kcal: 350, protein: 12, fat: 1.5, carbs: 71, emoji: "🍝")
        ]
        user.collection("dishes").document("soup").setData([
            "name": "Недільний суп", "emoji": "🍲", "ingredients": soup, "rawWeightG": 1800.0, "totals": potTotals,
            "per100g": ["kcal": 196.8, "p": 11.8, "f": 5.1, "c": 25.4],
            "createdAt": Timestamp(date: noon(daysBack: 9)), "updatedAt": Timestamp(date: noon(daysBack: 9))
        ])
        user.collection("dishes").document("omelette").setData([
            "name": "Omelette", "emoji": "🍳",
            "descriptionText": "Two eggs, a splash of milk, low heat, five minutes under a lid.",
            "ingredients": [
                ingredient("Яйце", grams: 120, kcal: 155, protein: 13, fat: 11, carbs: 1.1, emoji: "🥚"),
                ingredient("Молоко 2,5%", grams: 50, kcal: 53, protein: 2.9, fat: 2.5, carbs: 4.7, emoji: "🥛")
            ],
            "rawWeightG": 170.0, "cookedWeightG": 150.0,
            "totals": ["kcal": 212.5, "p": 17.1, "f": 14.5, "c": 3.7],
            "per100g": ["kcal": 141.7, "p": 11.4, "f": 9.7, "c": 2.5],
            "createdAt": Timestamp(date: noon(daysBack: 5)), "updatedAt": Timestamp(date: noon(daysBack: 5))
        ])
        guard scenario == .long else { return }
        let many = (0..<40).map {
            ingredient("Дуже довга назва інгредієнта з торговою маркою номер \($0 + 1)", grams: 125, kcal: 210, protein: 9, fat: 8, carbs: 25, emoji: "🥕")
        }
        for index in 0..<20 {
            user.collection("dishes").document("long\(index)").setData([
                "name": "Святкова запіканка з індичкою, броколі, вершками та трьома видами сиру за бабусиним рецептом \(index + 1)",
                "emoji": "🥘", "ingredients": many, "rawWeightG": 5000.0,
                "descriptionText": String(repeating: "Наріжте, змішайте, запікайте сорок хвилин. ", count: 40),
                "totals": ["kcal": 10500.0, "p": 450.0, "f": 400.0, "c": 1250.0],
                "per100g": ["kcal": 210.0, "p": 9.0, "f": 8.0, "c": 25.0],
                "createdAt": Timestamp(date: noon(daysBack: 20)), "updatedAt": Timestamp(date: noon(daysBack: 20 + index))
            ])
        }
    }

    private static func food(_ product: Product) -> [String: Any] {
        var data: [String: Any] = [
            "name": product.name, "per100g": product.macros(grams: 100), "source": "zakaz", "slug": "zakaz:\(product.id)",
            "emoji": product.emoji, "isLiquid": product.isLiquid,
            "createdAt": Timestamp(date: noon(daysBack: 50)), "updatedAt": Timestamp(date: noon(daysBack: 50))
        ]
        if let brand = product.brand { data["brand"] = brand }
        if let serving = product.serving { data["defaultServingG"] = serving }
        if let package = product.package { data["packageG"] = package }
        return data
    }

    private static func entry(_ product: Product, grams: Double, meal: String, daysBack: Int, order: Int) -> [String: Any] {
        let stamp = Timestamp(date: noon(daysBack: daysBack).addingTimeInterval(Double(order)))
        var data: [String: Any] = [
            "day": day(daysBack: daysBack), "meal": meal, "foodId": "foods/\(product.id)", "grams": grams,
            "cachedMacros": product.macros(grams: grams), "name": product.name, "emoji": product.emoji,
            "isLiquid": product.isLiquid, "createdAt": stamp, "updatedAt": stamp
        ]
        if let brand = product.brand { data["brand"] = brand }
        return data
    }

    private static func ingredient(
        _ name: String, grams: Double, kcal: Double, protein: Double, fat: Double, carbs: Double, emoji: String
    ) -> [String: Any] {
        [
            "name": name, "grams": grams, "source": "zakaz", "emoji": emoji,
            "per100g": ["kcal": kcal, "p": protein, "f": fat, "c": carbs]
        ]
    }

    private static func noon(daysBack: Int) -> Date {
        let today = CalendarDay.today()
        let calendar = AppCalendar.shared
        let base = calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day, hour: 12)) ?? AppClock.now()
        return calendar.date(byAdding: .day, value: -daysBack, to: base) ?? base
    }

    private static func day(daysBack: Int) -> String {
        CalendarDay(date: noon(daysBack: daysBack), timeZone: .current).iso
    }
}
#endif
