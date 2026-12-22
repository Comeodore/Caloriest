import Foundation
import OSLog

nonisolated enum RecipeShareError: Error, Equatable {
    case empty
    case malformed
    case unsupportedVersion(Int)
    case tooManyRecipes
    case tooManyIngredients
    case invalidValue
}

nonisolated enum RecipeShareCodec {

    static let maxRecipes = 15
    static let maxIngredientsPerDish = RecipeMath.ingredientCountRange.upperBound
    static let maxNameLength = RecipeMath.nameLengthRange.upperBound
    static let maxDescriptionLength = RecipeMath.descriptionLengthRange.upperBound
    static let maxBrandLength = 60
    static let maxEmojiLength = 8
    static let kcalPer100gRange: ClosedRange<Double> = 0...910
    static let macroPer100gRange: ClosedRange<Double> = 0...101
    static let maxMacroSumPer100g: Double = 105

    private static let logger: Logger = .caloriest(.sharing)

    static func dishes(from envelope: RecipeShareEnvelope) throws -> [Dish] {
        guard envelope.v == RecipeShareEnvelope.currentVersion else {
            logger.error("[Sharing] codec rejected: unsupported version=\(envelope.v, privacy: .public)")
            throw RecipeShareError.unsupportedVersion(envelope.v)
        }
        guard !envelope.d.isEmpty else {
            logger.error("[Sharing] codec rejected: zero recipes")
            throw RecipeShareError.empty
        }
        guard envelope.d.count <= maxRecipes else {
            logger.error("[Sharing] codec rejected: count=\(envelope.d.count, privacy: .public) > \(maxRecipes, privacy: .public)")
            throw RecipeShareError.tooManyRecipes
        }

        return try envelope.d.map(sanitizedDish(from:))
    }

    static func sanitizedDish(from wire: RecipeShareDish) throws -> Dish {
        guard !wire.ingredients.isEmpty else { throw RecipeShareError.invalidValue }
        guard wire.ingredients.count <= maxIngredientsPerDish else { throw RecipeShareError.tooManyIngredients }

        let name = clampedName(wire.name)
        guard !name.isEmpty else { throw RecipeShareError.invalidValue }

        let portions = try wire.ingredients.map { try sanitizedPortion(from: $0) }
        let rawWeight = RecipeMath.rawWeight(of: portions)
        guard rawWeight > 0 else { throw RecipeShareError.invalidValue }

        let cooked = try sanitizedCookedWeight(wire.cookedWeightG)
        let totals = RecipeMath.totals(of: portions)
        let effective = RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cooked)
        let per100g = try plausible(RecipeMath.per100g(totals: totals, effectiveWeight: effective))

        let ingredients = try wire.ingredients.map { try sanitizedIngredient(from: $0) }

        return Dish(
            id: nil,
            name: name,
            descriptionText: clampedDescription(wire.descriptionText),
            emoji: clampedEmoji(wire.emoji),
            imageURL: RecipeImageURL.sanitized(wire.imageURL),
            ingredients: ingredients,
            rawWeightG: rawWeight,
            cookedWeightG: cooked,
            totals: totals,
            per100g: per100g,
            isLiquid: wire.isLiquid,
            createdAt: nil,
            updatedAt: nil
        )
    }

    static func sanitizedPortion(from wire: RecipeShareIngredient) throws -> RecipeIngredientPortion {
        let grams = try gramsInRange(wire.grams)
        let macros = try sanitizedMacros(wire.per100g)
        return RecipeIngredientPortion(grams: grams, per100g: macros)
    }

    static func sanitizedIngredient(from wire: RecipeShareIngredient) throws -> DishIngredient {
        let name = clampedName(wire.name)
        guard !name.isEmpty else { throw RecipeShareError.invalidValue }
        let grams = try gramsInRange(wire.grams)
        let macros = try sanitizedMacros(wire.per100g)
        return DishIngredient(
            ingredientId: nil,
            name: name,
            brand: clampedBrand(wire.brand),
            grams: grams,
            per100g: macros,
            isLiquid: wire.isLiquid,
            emoji: clampedEmoji(wire.emoji),
            imageURL: nil,
            source: wire.source
        )
    }

    static func sanitizedMacros(_ wire: RecipeShareMacros) throws -> CachedMacros {
        try plausible(CachedMacros(kcal: wire.kcal, p: wire.p, f: wire.f, c: wire.c))
    }

    static func plausible(_ per100g: CachedMacros) throws -> CachedMacros {
        guard kcalPer100gRange.contains(per100g.kcal),
              [per100g.p, per100g.f, per100g.c].allSatisfy(macroPer100gRange.contains),
              per100g.p + per100g.f + per100g.c <= maxMacroSumPer100g else {
            throw RecipeShareError.invalidValue
        }
        return per100g
    }

    static func sanitizedCookedWeight(_ value: Double?) throws -> Double? {
        guard let value else { return nil }
        guard value.isFinite, RecipeMath.cookedWeightRange.contains(value) else {
            throw RecipeShareError.invalidValue
        }
        return value
    }

    static func gramsInRange(_ value: Double) throws -> Double {
        guard value.isFinite, RecipeMath.gramsRange.contains(value) else {
            throw RecipeShareError.invalidValue
        }
        return value
    }

    static func clampedName(_ value: String) -> String {
        clamped(value.trimmingCharacters(in: .whitespacesAndNewlines), to: maxNameLength)
    }

    static func clampedBrand(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return clamped(trimmed, to: maxBrandLength)
    }

    static func clampedDescription(_ value: String?) -> String? {
        guard let trimmed = value?.trimmedNonEmpty else { return nil }
        return clamped(trimmed, to: maxDescriptionLength)
    }

    static func clampedEmoji(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return clamped(trimmed, to: maxEmojiLength)
    }

    static func clamped(_ value: String, to limit: Int) -> String {
        value.count <= limit ? value : String(value.prefix(limit))
    }
}
