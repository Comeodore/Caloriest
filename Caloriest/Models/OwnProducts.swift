import Foundation

nonisolated struct OwnProducts {

    private let byBarcode: [String: Food]
    private let bySlug: [String: Food]

    init(foods: [Food]) {
        byBarcode = Self.index(foods) { $0.barcode?.trimmedNonEmpty.map(BarcodeFormat.gtin14) }
        bySlug = Self.index(foods) { $0.slug?.trimmedNonEmpty }
    }

    func match(barcode: String?, slug: String) -> Food? {
        barcode?.trimmedNonEmpty.flatMap { byBarcode[BarcodeFormat.gtin14($0)] } ?? bySlug[slug]
    }

    private static func index(_ foods: [Food], by key: (Food) -> String?) -> [String: Food] {
        Dictionary(foods.compactMap { food in key(food).map { ($0, food) } }, uniquingKeysWith: { first, _ in first })
    }
}
