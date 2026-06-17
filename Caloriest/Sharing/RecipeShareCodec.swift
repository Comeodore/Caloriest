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
    static let maxBrandLength = 60
    static let maxEmojiLength = 8
    static let maxDecompressedBytes = 256 * 1024

    private static let logger: Logger = .caloriest(.sharing)

    static func encode(_ dishes: [Dish]) throws -> String {
        guard !dishes.isEmpty else {
            logger.error("[Sharing] encode rejected: empty selection")
            throw RecipeShareError.empty
        }
        guard dishes.count <= maxRecipes else {
            logger.error("[Sharing] encode rejected: count=\(dishes.count, privacy: .public) > \(maxRecipes, privacy: .public)")
            throw RecipeShareError.tooManyRecipes
        }
        for dish in dishes where dish.ingredients.count > maxIngredientsPerDish {
            logger
                .error(
                    "[Sharing] encode rejected: ingredients=\(dish.ingredients.count, privacy: .public) > \(maxIngredientsPerDish, privacy: .public)"
                )
            throw RecipeShareError.tooManyIngredients
        }

        let envelope = RecipeShareEnvelope(dishes: dishes)
        let encoder = JSONEncoder()
        let json = try encoder.encode(envelope)
        let compressed = try (json as NSData).compressed(using: .zlib) as Data
        let payload = base64urlEncode(compressed)
        logger
            .info(
                "[Sharing] encode success: recipes=\(dishes.count, privacy: .public) jsonBytes=\(json.count, privacy: .public) payloadBytes=\(payload.utf8.count, privacy: .public)"
            )
        return payload
    }

    static func decode(_ string: String) throws -> [Dish] {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            logger.error("[Sharing] decode rejected: empty payload")
            throw RecipeShareError.empty
        }
        guard let compressed = base64urlDecode(trimmed) else {
            logger.error("[Sharing] decode rejected: base64url failure")
            throw RecipeShareError.malformed
        }
        guard let json = try? (compressed as NSData).decompressed(using: .zlib) as Data else {
            logger.error("[Sharing] decode rejected: zlib decompress failure")
            throw RecipeShareError.malformed
        }
        guard json.count <= maxDecompressedBytes else {
            logger
                .error(
                    "[Sharing] decode rejected: decompressed=\(json.count, privacy: .public) > \(maxDecompressedBytes, privacy: .public)"
                )
            throw RecipeShareError.malformed
        }
        guard let envelope = try? JSONDecoder().decode(RecipeShareEnvelope.self, from: json) else {
            logger.error("[Sharing] decode rejected: JSON decode failure")
            throw RecipeShareError.malformed
        }

        guard envelope.v == RecipeShareEnvelope.currentVersion else {
            logger.error("[Sharing] decode rejected: unsupported version=\(envelope.v, privacy: .public)")
            throw RecipeShareError.unsupportedVersion(envelope.v)
        }
        guard !envelope.d.isEmpty else {
            logger.error("[Sharing] decode rejected: zero recipes")
            throw RecipeShareError.empty
        }
        guard envelope.d.count <= maxRecipes else {
            logger.error("[Sharing] decode rejected: count=\(envelope.d.count, privacy: .public) > \(maxRecipes, privacy: .public)")
            throw RecipeShareError.tooManyRecipes
        }

        let dishes = try envelope.d.map(sanitizedDish(from:))
        logger.info("[Sharing] decode success: recipes=\(dishes.count, privacy: .public)")
        return dishes
    }

    private static func sanitizedDish(from wire: RecipeShareDish) throws -> Dish {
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
        let per100g = RecipeMath.per100g(totals: totals, effectiveWeight: effective)

        let ingredients = try wire.ingredients.map { try sanitizedIngredient(from: $0) }

        return Dish(
            id: nil,
            name: name,
            emoji: clampedEmoji(wire.emoji),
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

    private static func sanitizedPortion(from wire: RecipeShareIngredient) throws -> RecipeIngredientPortion {
        let grams = try gramsInRange(wire.grams)
        let macros = try sanitizedMacros(wire.per100g)
        return RecipeIngredientPortion(grams: grams, per100g: macros)
    }

    private static func sanitizedIngredient(from wire: RecipeShareIngredient) throws -> DishIngredient {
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
            emoji: clampedEmoji(wire.emoji)
        )
    }

    private static func sanitizedMacros(_ wire: RecipeShareMacros) throws -> CachedMacros {
        try CachedMacros(
            kcal: finiteNonNegative(wire.kcal),
            p: finiteNonNegative(wire.p),
            f: finiteNonNegative(wire.f),
            c: finiteNonNegative(wire.c)
        )
    }

    private static func sanitizedCookedWeight(_ value: Double?) throws -> Double? {
        guard let value else { return nil }
        guard value.isFinite, RecipeMath.cookedWeightRange.contains(value) else {
            throw RecipeShareError.invalidValue
        }
        return value
    }

    private static func gramsInRange(_ value: Double) throws -> Double {
        guard value.isFinite, RecipeMath.gramsRange.contains(value) else {
            throw RecipeShareError.invalidValue
        }
        return value
    }

    private static func finiteNonNegative(_ value: Double) throws -> Double {
        guard value.isFinite, value >= 0 else { throw RecipeShareError.invalidValue }
        return value
    }

    private static func clampedName(_ value: String) -> String {
        clamped(value.trimmingCharacters(in: .whitespacesAndNewlines), to: maxNameLength)
    }

    private static func clampedBrand(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return clamped(trimmed, to: maxBrandLength)
    }

    private static func clampedEmoji(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return clamped(trimmed, to: maxEmojiLength)
    }

    private static func clamped(_ value: String, to limit: Int) -> String {
        value.count <= limit ? value : String(value.prefix(limit))
    }

    private static func base64urlEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func base64urlDecode(_ string: String) -> Data? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64.append(String(repeating: "=", count: 4 - remainder))
        }
        return Data(base64Encoded: base64)
    }
}
