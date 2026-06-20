import SwiftUI

struct RecipeEmojiChip: View {

    let emoji: String?
    var size: CGFloat = 38
    var radius: CGFloat = Radius.recipeEmojiChip

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(backgroundFill)
            .frame(width: size, height: size)
            .overlay(glyph)
            .accessibilityHidden(true)
    }

    private var backgroundFill: Color {
        trimmedEmoji != nil ? AppColor.bgTint : AppColor.accentWarn.opacity(0.16)
    }

    @ViewBuilder
    private var glyph: some View {
        if let glyph = trimmedEmoji {
            Text(glyph)
                .font(.system(size: (size * 0.55).rounded()))
        } else {
            Image(systemName: "fork.knife")
                .font(.system(size: (size * 0.55).rounded(), weight: .medium))
                .foregroundStyle(AppColor.accentWarn)
        }
    }

    private var trimmedEmoji: String? {
        guard let emoji else { return nil }
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
