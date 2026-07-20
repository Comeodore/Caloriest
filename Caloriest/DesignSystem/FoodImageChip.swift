import SwiftUI

struct FoodImageChip: View {

    var imageURL: String?
    var size: CGFloat = 48
    var radius: CGFloat = 12
    var tint: Color = AppColor.accentCarbs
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
            .fill(emptyGlyphBackground)
    }

    private var placeholderGlyph: some View {
        Image(systemName: "fork.knife")
            .font(.system(size: (size * 0.55).rounded(), weight: .medium))
            .foregroundStyle(tint)
    }

    private var resolvedImageURL: URL? {
        guard let imageURL else { return nil }
        let cleaned = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return URL(string: cleaned)
    }
}

extension FoodImageChip {

    static func recipe(
        imageURL: String? = nil,
        size: CGFloat = 48,
        radius: CGFloat = Radius.recipeImageChip
    ) -> FoodImageChip {
        FoodImageChip(
            imageURL: imageURL,
            size: size,
            radius: radius,
            tint: AppColor.accentWarn,
            emptyGlyphBackground: AppColor.accentWarn.opacity(0.16)
        )
    }
}
