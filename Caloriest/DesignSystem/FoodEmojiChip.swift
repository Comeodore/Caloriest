import SwiftUI

struct FoodEmojiChip: View {

    var imageURL: String?
    let emoji: String?
    var size: CGFloat = 48
    var radius: CGFloat = 12
    var tint: Color = AppColor.accentCarbs
    var glyphScale: CGFloat = 0.6
    var emptyGlyphBackground: Color = AppColor.bgTint
    var imageLoadingFill: Color = AppColor.photoChipBackground
    var imageVariant: FoodImageVariant = .chip

    var body: some View {
        chip.accessibilityHidden(true)
    }

    @ViewBuilder
    private var chip: some View {
        if let url = resolvedImageURL {
            FoodImageView(
                url: url,
                inset: (size * 0.04).rounded(),
                radius: radius,
                variant: imageVariant,
                loadingFill: imageLoadingFill
            ) {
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
            .fill(trimmedEmoji != nil ? AppColor.bgTint : emptyGlyphBackground)
    }

    @ViewBuilder
    private var placeholderGlyph: some View {
        if let glyph = trimmedEmoji {
            Text(glyph)
                .font(.system(size: (size * glyphScale).rounded()))
        } else {
            Image(systemName: "fork.knife")
                .font(.system(size: (size * 0.55).rounded(), weight: .medium))
                .foregroundStyle(tint)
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

extension FoodEmojiChip {

    static func recipe(
        imageURL: String? = nil,
        emoji: String?,
        size: CGFloat = 48,
        radius: CGFloat = Radius.recipeEmojiChip
    ) -> FoodEmojiChip {
        FoodEmojiChip(
            imageURL: imageURL,
            emoji: emoji,
            size: size,
            radius: radius,
            tint: AppColor.accentWarn,
            glyphScale: 0.55,
            emptyGlyphBackground: AppColor.accentWarn.opacity(0.16)
        )
    }
}
