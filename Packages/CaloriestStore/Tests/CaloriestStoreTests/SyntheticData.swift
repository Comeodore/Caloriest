@testable import CaloriestStore
import Foundation
import GRDB

struct SyntheticData {

    let dataset: Dataset

    init(products: Int = 400, recipes: Int = 30, days: Int = 120) {
        let lastDay = CalendarDay(year: 2026, month: 12, day: 23)
        var random = SeededRandom(seed: 7)
        var data = Dataset()
        let start = Instant(milliseconds: 1_770_000_000_000)
        var ids = OrderedIDs(at: start)
        let words = ["Сир", "Milk", "Йогурт", "Bread", "Хліб", "Apple", "Сік", "Chicken", "Рис", "Pasta"]

        for index in 0..<products {
            var product = NewProduct(
                name: "\(words[index % words.count]) \(words[(index / 7) % words.count]) \(index)",
                brand: index % 3 == 0 ? nil : "Brand \(index % 40)",
                source: .zakaz,
                catalogSlug: "zakaz:\(100_000 + index)",
                hasImage: true,
                barcode: String(4_820_000_000_000 + index),
                isLiquid: index % 9 == 0,
                per100: Nutrition(
                    kcal: Double(random.next(upTo: 500_000)) / 1000,
                    macros: Macros(
                        protein: Double(random.next(upTo: 30_000)) / 1000,
                        fat: Double(random.next(upTo: 30_000)) / 1000,
                        carbs: Double(random.next(upTo: 60_000)) / 1000
                    )
                ),
                packageG: 500
            )
            product.servingG = index % 5 == 0 ? 30 : nil
            var food = product.food(id: ids.next(), inLibrary: index % 4 != 0, createdAt: start)
            if index % 4 == 0, index < products * 6 / 10 { food.lastUsedInRecipeAt = Instant(milliseconds: start.milliseconds + Int64(index)) }
            data.foods.append(food)
        }
        for index in 0..<recipes {
            data.recipes.append(Recipe(
                id: ids.next(), inLibrary: index % 10 != 9, name: "Recipe \(index)", description: "Boil and serve",
                photoId: nil, isLiquid: false, cookedWeightG: index % 2 == 0 ? 600 : nil, createdAt: start,
                ingredients: (0..<5).map { _ in
                    Recipe.Ingredient(
                        id: ids.next(),
                        foodId: data.foods[random.next(upTo: data.foods.count)].id,
                        grams: Double(10 + random.next(upTo: 300))
                    )
                }
            ))
        }
        let meals = Meal.allCases
        for offset in 0..<days {
            let day = lastDay.adding(days: offset - days + 1)
            for slot in 0..<10 {
                let isRecipe = slot == 9
                let food = data.foods[random.next(upTo: data.foods.count)]
                let grams = Double(20 + random.next(upTo: 400))
                let eaten = food.per100.scaled(by: grams / 100)
                data.diaryEntries.append(DiaryEntry(
                    id: ids.next(), day: day, meal: meals[slot % 4],
                    foodId: isRecipe ? nil : food.id,
                    recipeId: isRecipe ? data.recipes[random.next(upTo: data.recipes.count)].id : nil,
                    grams: grams, kcal: eaten.kcal, proteinG: eaten.macros?.protein, fatG: eaten.macros?.fat, carbsG: eaten.macros?.carbs,
                    createdAt: Instant(milliseconds: start.milliseconds + Int64(offset * 86_400_000 + slot * 3_600_000))
                ).rounded())
            }
        }
        for offset in 0..<(days / 12) {
            data.weights.append(Weight(day: lastDay.adding(days: -7 * offset), kg: 80 + Double(offset % 10) / 10))
            data.measurements.append(Measurements(
                day: lastDay.adding(days: -7 * offset),
                values: [.waistCm: 90 + Double(offset % 10) / 10, .bicepsLeftCm: 35.5]
            ))
        }
        data.dailyTargets = (0..<5).map {
            DailyTarget(
                firstDay: lastDay.adding(days: -20 * $0),
                target: DayTarget(kcal: 2000 + $0, macros: Macros(protein: 150, fat: 66.667, carbs: 200))
            )
        }
        data.profiles = [Self.profile]
        dataset = data
    }

    static let profile = Profile(
        displayName: "Test", sex: .male, dateOfBirth: CalendarDay(year: 1990, month: 2, day: 28), heightCm: 180,
        activity: .light, goal: .lose, targetWeightKg: 75, pacePercent: 15
    )

    static func insertProfileOfContract3(in db: Database) throws {
        try db.execute(
            sql: """
            INSERT INTO profiles (displayName, sex, dateOfBirth, heightCm, activity, goal, targetWeightKg, pacePercent)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            arguments: [
                profile.displayName, profile.sex.rawValue, profile.dateOfBirth, profile.heightCm, profile.activity.rawValue,
                profile.goal.rawValue, profile.targetWeightKg, profile.pacePercent
            ]
        )
    }
}

struct SeededRandom: RandomNumberGenerator {

    private var state: UInt64

    init(seed: UInt64) {
        state = seed &* 0x9E37_79B9_7F4A_7C15 | 1
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func next(upTo limit: Int) -> Int {
        Int(next() % UInt64(limit))
    }
}
