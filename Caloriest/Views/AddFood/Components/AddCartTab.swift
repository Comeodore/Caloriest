import Foundation

enum AddCartTab: String, CaseIterable, Identifiable {

    case products
    case recipes

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .products: String(localized: "Products")
        case .recipes: String(localized: "Recipes")
        }
    }
}
