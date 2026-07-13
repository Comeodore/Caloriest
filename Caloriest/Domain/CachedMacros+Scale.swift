import Foundation

nonisolated extension CachedMacros {

    func scaled(by factor: Double) -> CachedMacros {
        CachedMacros(
            kcal: kcal * factor,
            p: p * factor,
            f: f * factor,
            c: c * factor
        )
    }
}
