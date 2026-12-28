import CaloriestStore
import Foundation

nonisolated enum RowID {
    static func text(_ id: UUID) -> String {
        id.uuidString
    }

    static func uuid(_ text: String?) -> UUID? {
        guard let last = text?.split(separator: "/").last else { return nil }
        return UUID(uuidString: String(last))
    }
}

nonisolated extension CachedMacros {
    init(_ nutrition: Nutrition) {
        self.init(
            kcal: nutrition.kcal,
            p: nutrition.macros?.protein ?? 0,
            f: nutrition.macros?.fat ?? 0,
            c: nutrition.macros?.carbs ?? 0
        )
    }

    var nutrition: Nutrition {
        Nutrition(kcal: kcal, macros: areMacrosUnknown ? nil : Macros(protein: p, fat: f, carbs: c))
    }
}

nonisolated extension CalendarDay {
    init(_ row: CaloriestStore.CalendarDay) {
        self.init(year: row.year, month: row.month, day: row.day)
    }

    var row: CaloriestStore.CalendarDay {
        CaloriestStore.CalendarDay(year: year, month: month, day: day)
    }
}

nonisolated extension Meal {
    init(_ row: CaloriestStore.Meal) {
        switch row {
        case .breakfast: self = .breakfast
        case .lunch: self = .lunch
        case .dinner: self = .dinner
        case .snacks: self = .snacks
        }
    }

    var row: CaloriestStore.Meal {
        switch self {
        case .breakfast: .breakfast
        case .lunch: .lunch
        case .dinner: .dinner
        case .snacks: .snacks
        }
    }
}

nonisolated extension FoodSource {
    init(_ row: CaloriestStore.FoodSource?) {
        switch row {
        case CaloriestStore.FoodSource.userCreated, nil: self = .userCreated
        case CaloriestStore.FoodSource.silpo: self = .silpo
        case CaloriestStore.FoodSource.off: self = .off
        case CaloriestStore.FoodSource.gemini: self = .gemini
        default: self = .zakaz
        }
    }

    var row: CaloriestStore.FoodSource {
        switch self {
        case .userCreated: .userCreated
        case .zakaz: .zakaz
        case .silpo: .silpo
        case .off: .off
        case .gemini: .gemini
        }
    }
}

nonisolated extension Sex {
    init(_ row: CaloriestStore.Sex) {
        switch row {
        case .male: self = .male
        case .female: self = .female
        case .preferNotToSay: self = .preferNotToSay
        }
    }

    var row: CaloriestStore.Sex {
        switch self {
        case .male: .male
        case .female: .female
        case .preferNotToSay: .preferNotToSay
        }
    }
}

nonisolated extension ActivityLevel {
    init(_ row: CaloriestStore.ActivityLevel) {
        switch row {
        case .sedentary: self = .sedentary
        case .light: self = .light
        case .moderate: self = .moderate
        case .active: self = .active
        case .veryActive: self = .veryActive
        }
    }

    var row: CaloriestStore.ActivityLevel {
        switch self {
        case .sedentary: .sedentary
        case .light: .light
        case .moderate: .moderate
        case .active: .active
        case .veryActive: .veryActive
        }
    }
}

nonisolated extension Goal {
    init(_ row: CaloriestStore.Goal) {
        switch row {
        case .lose: self = .lose
        case .maintain: self = .maintain
        case .gain: self = .gain
        }
    }

    var row: CaloriestStore.Goal {
        switch self {
        case .lose: .lose
        case .maintain: .maintain
        case .gain: .gain
        }
    }
}

nonisolated extension CaloriestStore.Food {
    var pictureURL: String? {
        guard hasImage, let catalogSlug else { return nil }
        return CatalogPicture.address(slug: catalogSlug)
    }
}

nonisolated extension NewProduct {
    init(
        name: String,
        brand: String?,
        source: FoodSource,
        slug: String?,
        imageURL: String?,
        barcode: String?,
        isLiquid: Bool,
        per100g: CachedMacros,
        servingG: Double?,
        packageG: Double?
    ) {
        let pictureSlug = CatalogPicture.slug(in: imageURL)
        let catalogSlug = slug?.trimmedNonEmpty ?? pictureSlug
        self.init(
            name: name,
            brand: brand,
            source: source.row,
            catalogSlug: catalogSlug,
            hasImage: pictureSlug != nil && pictureSlug == catalogSlug,
            barcode: barcode,
            isLiquid: isLiquid,
            per100: per100g.nutrition,
            servingG: servingG.flatMap { $0 > 0 ? $0 : nil },
            packageG: packageG.flatMap { $0 > 0 ? $0 : nil }
        )
    }
}

nonisolated extension Food {
    init(_ row: CaloriestStore.Food) {
        self.init(
            id: RowID.text(row.id),
            name: row.name,
            brand: row.brand,
            barcode: row.barcode,
            slug: row.catalogSlug,
            per100g: CachedMacros(row.per100),
            defaultServingG: row.servingG,
            packageG: row.packageG,
            source: FoodSource(row.source),
            isLiquid: row.isLiquid,
            imageURL: row.pictureURL
        )
    }

    var newProduct: NewProduct {
        NewProduct(
            name: name,
            brand: brand,
            source: source,
            slug: slug,
            imageURL: imageURL,
            barcode: barcode,
            isLiquid: isLiquid ?? false,
            per100g: per100g,
            servingG: defaultServingG,
            packageG: packageG
        )
    }
}

nonisolated extension Ingredient {
    init(_ row: CaloriestStore.Food) {
        self.init(
            id: RowID.text(row.id),
            name: row.name,
            brand: row.brand,
            barcode: row.barcode,
            per100g: CachedMacros(row.per100),
            isLiquid: row.isLiquid,
            imageURL: row.pictureURL,
            source: FoodSource(row.source)
        )
    }

    var newProduct: NewProduct {
        NewProduct(
            name: name,
            brand: brand,
            source: source,
            slug: nil,
            imageURL: imageURL,
            barcode: barcode,
            isLiquid: isLiquid ?? false,
            per100g: per100g,
            servingG: nil,
            packageG: nil
        )
    }

    static func recent(_ rows: [CaloriestStore.Food]) -> [Ingredient] {
        var seen: Set<String> = []
        return rows.map(Ingredient.init).filter { seen.insert($0.identity.normalizedNameBrandKey).inserted }
    }
}

nonisolated extension DishIngredient {
    init(_ line: RecipeCard.Line) {
        self.init(
            ingredientId: RowID.text(line.food.id),
            name: line.food.name,
            brand: line.food.brand,
            grams: line.ingredient.grams,
            per100g: CachedMacros(line.food.per100),
            isLiquid: line.food.isLiquid,
            imageURL: line.food.pictureURL,
            source: FoodSource(line.food.source)
        )
    }

    var newProduct: NewProduct {
        NewProduct(
            name: name,
            brand: brand,
            source: source ?? .userCreated,
            slug: nil,
            imageURL: imageURL,
            barcode: nil,
            isLiquid: isLiquid ?? false,
            per100g: per100g,
            servingG: nil,
            packageG: nil
        )
    }

    func isSame(as row: CaloriestStore.Food) -> Bool {
        IngredientIdentity(barcode: nil, name: row.name, brand: row.brand).matches(identity)
            && (isLiquid ?? false) == row.isLiquid
            && newProduct.per100.roundedToColumns == CachedMacros(row.per100).nutrition.roundedToColumns
    }
}

nonisolated extension Nutrition {
    var roundedToColumns: Nutrition {
        func rounded(_ value: Double) -> Double {
            (value * 1000).rounded() / 1000
        }
        return Nutrition(
            kcal: rounded(kcal),
            macros: macros.map { Macros(protein: rounded($0.protein), fat: rounded($0.fat), carbs: rounded($0.carbs)) }
        )
    }
}

nonisolated extension Dish {
    init(_ card: RecipeCard) {
        self.init(
            id: RowID.text(card.recipe.id),
            name: card.recipe.name,
            descriptionText: card.recipe.description,
            imageURL: card.recipe.photoId.flatMap(RecipeImageURL.canonical(id:)),
            ingredients: card.lines.map(DishIngredient.init),
            rawWeightG: card.rawWeightG,
            cookedWeightG: card.recipe.cookedWeightG,
            totals: CachedMacros(card.totals),
            per100g: CachedMacros(card.per100),
            isLiquid: card.recipe.isLiquid,
            isReceived: card.recipe.isReceived,
            authorName: card.recipe.authorName
        )
    }
}

nonisolated extension DiaryEntry {
    init(_ line: DiaryLine) {
        let picture: String? = switch line.picture {
        case let .product(slug): CatalogPicture.address(slug: slug)
        case let .recipe(photoId): RecipeImageURL.canonical(id: photoId)
        case nil: nil
        }
        self.init(
            id: RowID.text(line.entry.id),
            meal: Meal(line.entry.meal),
            foodId: line.entry.foodId.map(RowID.text),
            dishId: line.entry.recipeId.map(RowID.text),
            grams: line.entry.grams,
            cachedMacros: CachedMacros(line.entry.nutrition),
            name: line.name,
            brand: line.brand,
            isLiquid: line.isLiquid,
            imageURL: picture,
            isReceived: line.isReceived
        )
    }
}

nonisolated extension WeightEntry {
    init(_ row: Weight) {
        self.init(id: row.day.iso, kg: row.kg)
    }
}

nonisolated extension MeasurementKind {
    var row: Measurements.Field {
        switch self {
        case .neck: .neckCm
        case .shoulders: .shouldersCm
        case .chest: .chestCm
        case .waist: .waistCm
        case .hips: .hipsCm
        case .bicepsLeft: .bicepsLeftCm
        case .bicepsRight: .bicepsRightCm
        case .forearmLeft: .forearmLeftCm
        case .forearmRight: .forearmRightCm
        case .wristLeft: .wristLeftCm
        case .wristRight: .wristRightCm
        case .thighLeft: .thighLeftCm
        case .thighRight: .thighRightCm
        case .calfLeft: .calfLeftCm
        case .calfRight: .calfRightCm
        }
    }
}

nonisolated extension BodyMeasurements {
    init(_ row: Measurements) {
        self.init(day: CalendarDay(row.day))
        for kind in MeasurementKind.allCases {
            self[kind] = row.values[kind.row]
        }
    }

    var row: Measurements {
        Measurements(day: day.row, values: Dictionary(uniqueKeysWithValues: values.map { ($0.row, $1) }))
    }
}

nonisolated extension DayTarget {
    init(_ row: CaloriestStore.DayTarget) {
        self.init(
            kcal: row.kcal,
            macros: MacroGrams(protein: row.macros.protein, fat: row.macros.fat, carbs: row.macros.carbs)
        )
    }

    var row: CaloriestStore.DayTarget {
        CaloriestStore.DayTarget(kcal: kcal, macros: Macros(protein: protein, fat: fat, carbs: carbs))
    }
}

nonisolated extension CalculatedTarget {
    var row: CaloriestStore.CalculatedTarget {
        CaloriestStore.CalculatedTarget(target: target.row, forKg: forKg)
    }
}

nonisolated extension PrivateProfile {
    init(_ row: Profile, targets: [CaloriestStore.DailyTarget]) {
        let pace = row.pacePercent.map { Double($0) / 100 }
        let manual = row.manualTarget
        let history = Dictionary(
            targets.map { (CalendarDay($0.firstDay), DayTarget($0.target)) },
            uniquingKeysWith: { $1 }
        )
        self.init(
            displayName: row.displayName,
            sex: Sex(row.sex),
            dateOfBirth: CalendarDay(row.dateOfBirth),
            heightCm: row.heightCm,
            activity: ActivityLevel(row.activity),
            goal: Goal(row.goal),
            targetKg: row.targetWeightKg,
            deficitPct: row.goal == .lose ? pace.map { -$0 } : row.goal == .gain ? pace : nil,
            macroSplit: manual.flatMap {
                MacroMath.split(fromGramsProtein: $0.macros.protein, fat: $0.macros.fat, carbs: $0.macros.carbs)
            } ?? .default,
            manualDailyKcal: manual?.kcal,
            manualMacrosG: manual.map {
                MacroTargetsG(protein: $0.macros.protein, fat: $0.macros.fat, carbs: $0.macros.carbs)
            },
            calculatedForKg: row.calculatedForKg,
            targetHistory: history.isEmpty ? nil : TargetHistory(history)
        )
    }

    var row: Profile {
        Profile(
            displayName: displayName,
            sex: sex.row,
            dateOfBirth: dateOfBirth.row,
            heightCm: heightCm,
            activity: activity.row,
            goal: goal.row,
            targetWeightKg: goal == .maintain ? nil : targetKg,
            pacePercent: goal == .maintain ? nil : deficitPct.map { Int((abs($0) * 100).rounded()) }
        )
    }

    func applying(_ plan: UserPlan) -> PrivateProfile {
        var copy = self
        copy.sex = plan.sex
        copy.dateOfBirth = CalendarDay(date: plan.dateOfBirth, timeZone: .current)
        copy.heightCm = plan.heightCm
        copy.activity = plan.activity
        copy.goal = plan.goal
        copy.targetKg = plan.targetKg
        copy.deficitPct = plan.deficitPct
        return copy
    }
}

nonisolated extension WriteSubject {
    init(_ subject: ChangeSubject) {
        switch subject {
        case .diary: self = .diary
        case .product: self = .product
        case .recipe: self = .recipe
        case .weight: self = .weight
        case .measurements: self = .measurements
        case .dailyTarget: self = .dailyTarget
        case .plan: self = .plan
        case .profile: self = .profile
        }
    }
}
