import SwiftUI

struct FoodThumb: View {

    struct Category {
        let glyph: FoodGlyphName
        let tint: Color
    }

    static let defaultCategory = Category(glyph: .forkKnife, tint: AppColor.accentCarbs)

    static let categories: [(pattern: String, category: Category)] = [
        ("yogurt milk latte cheese cream",
         Category(glyph: .dropFill, tint: AppColor.accentProtein)),
        ("chicken beef salmon tofu egg pork fish",
         Category(glyph: .flameFill, tint: AppColor.accentFat)),
        ("oat rice quinoa pasta bread toast",
         Category(glyph: .circleDashed, tint: AppColor.accentWarn)),
        ("apple banana blueberr berry grape",
         Category(glyph: .heartFill, tint: AppColor.accentFat)),
        ("almond nut seed",
         Category(glyph: .sparkles, tint: AppColor.accentWarn)),
        ("chocolate cookie cake sweet dessert",
         Category(glyph: .starFill, tint: AppColor.accentFat))
    ]

    let foodId: String?
    let name: String?
    var size: CGFloat = 36
    var radius: CGFloat = 9

    private var category: Category {
        let haystack = (name ?? "").lowercased()
        guard !haystack.isEmpty else { return Self.defaultCategory }
        for entry in Self.categories {
            let needles = entry.pattern.split(separator: " ").map(String.init)
            for needle in needles where haystack.contains(needle) {
                return entry.category
            }
        }
        return Self.defaultCategory
    }

    var body: some View {
        let cat = category
        let glyphSize = (size * 0.55).rounded()
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(cat.tint.opacity(0.16))
            .frame(width: size, height: size)
            .overlay(
                FoodGlyph(name: cat.glyph, color: cat.tint, size: glyphSize)
            )
    }
}
