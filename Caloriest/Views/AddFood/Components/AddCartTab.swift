import Foundation

enum AddCartTab: String, CaseIterable, Identifiable {

    case products
    case recipes

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .products: "Products"
        case .recipes: "Recipes"
        }
    }
}
