import Foundation

nonisolated enum ProductLookup<Found> {

    case found(Found)
    case incomplete(ProductPrefill)
    case shopSilent
    case notFound

    init(
        _ product: FoodProduct?,
        scanned barcode: String? = nil,
        picked hit: FoodSearchHit? = nil,
        as make: (FoodProduct) -> Found?
    ) {
        let prefill = ProductPrefill(product: product, hit: hit, barcode: barcode)
        if let product, product.found, let found = make(product) {
            self = .found(found)
        } else if product?.partial == true, product?.name?.trimmedNonEmpty == nil {
            self = .shopSilent
        } else if prefill.name != nil {
            self = .incomplete(prefill)
        } else {
            self = .notFound
        }
    }
}

nonisolated enum ShopSilence {

    static let lookupMessage = String(
        localized: "One shop didn't answer, so the product may still be there. Try again."
    )
}

nonisolated extension ProductPrefill {

    init(product: FoodProduct?, hit: FoodSearchHit?, barcode: String?) {
        let picture = [product?.imageURL, hit?.imageURL]
            .compactMap { $0 }
            .first { URL(string: $0).map(FoodImageCachePolicy.isProxyHosted) ?? false }
        self.init(
            name: product?.name?.trimmedNonEmpty ?? hit?.name.trimmedNonEmpty,
            brand: product?.brand?.trimmedNonEmpty ?? hit?.brand?.trimmedNonEmpty,
            barcode: barcode ?? product?.barcode ?? hit?.barcode,
            imageURL: picture,
            isLiquid: product?.isLiquid ?? hit?.isLiquid,
            per100g: ProxyMacros(
                kcal: product?.per100g.kcal ?? hit?.kcal100,
                protein: product?.per100g.protein ?? hit?.protein100,
                fat: product?.per100g.fat ?? hit?.fat100,
                carbs: product?.per100g.carbs ?? hit?.carbs100
            )
        )
    }
}
