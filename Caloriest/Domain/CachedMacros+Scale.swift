import Foundation

nonisolated extension CachedMacros {

    var areMacrosUnknown: Bool {
        kcal > 0 && p == 0 && f == 0 && c == 0
    }

    func scaled(by factor: Double) -> CachedMacros {
        CachedMacros(
            kcal: kcal * factor,
            p: p * factor,
            f: f * factor,
            c: c * factor
        )
    }
}
