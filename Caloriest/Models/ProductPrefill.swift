import Foundation

nonisolated struct ProductPrefill: Hashable {

    var name: String?
    var brand: String?
    var barcode: String?
    var imageURL: String?
    var isLiquid: Bool?
    var per100g: ProxyMacros?
}
