import SwiftUI

struct FoodEmojiChip: View {

    let emoji: String?
    let foodId: String?
    let name: String?
    var size: CGFloat = 36
    var radius: CGFloat = 9

    var body: some View {
        if let glyph = trimmedEmoji {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: size, height: size)
                .overlay(
                    Text(glyph)
                        .font(.system(size: (size * 0.6).rounded()))
                )
                .accessibilityHidden(true)
        } else {
            FoodThumb(foodId: foodId, name: name, size: size, radius: radius)
        }
    }

    private var trimmedEmoji: String? {
        guard let emoji else { return nil }
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
