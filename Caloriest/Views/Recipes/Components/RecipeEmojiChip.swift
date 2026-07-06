import SwiftUI

struct RecipeEmojiChip: View {

    var imageURL: String?
    let emoji: String?
    var size: CGFloat = 38
    var radius: CGFloat = Radius.recipeEmojiChip

    var body: some View {
        chip.accessibilityHidden(true)
    }

    @ViewBuilder
    private var chip: some View {
        if let url = resolvedImageURL {
            FoodImageView(url: url, inset: (size * 0.08).rounded(), radius: radius) {
                fallbackFill.overlay(placeholderGlyph)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(AppColor.separator, lineWidth: 0.5)
            )
        } else {
            fallbackFill
                .frame(width: size, height: size)
                .overlay(placeholderGlyph)
        }
    }

    private var fallbackFill: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(backgroundFill)
    }

    private var backgroundFill: Color {
        trimmedEmoji != nil ? AppColor.bgTint : AppColor.accentWarn.opacity(0.16)
    }

    @ViewBuilder
    private var placeholderGlyph: some View {
        if let glyph = trimmedEmoji {
            Text(glyph)
                .font(.system(size: (size * 0.55).rounded()))
        } else {
            Image(systemName: "fork.knife")
                .font(.system(size: (size * 0.55).rounded(), weight: .medium))
                .foregroundStyle(AppColor.accentWarn)
        }
    }

    private var resolvedImageURL: URL? {
        guard let imageURL else { return nil }
        let cleaned = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return URL(string: cleaned)
    }

    private var trimmedEmoji: String? {
        guard let emoji else { return nil }
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
