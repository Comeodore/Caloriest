import SwiftUI

struct FoodEmojiChip: View {

    let imageURL: String?
    let emoji: String?
    var size: CGFloat = 36
    var radius: CGFloat = 9

    var body: some View {
        chip.accessibilityHidden(true)
    }

    @ViewBuilder
    private var chip: some View {
        if let url = resolvedImageURL {
            ZStack {
                AppColor.photoChipBackground
                placeholderGlyph
                FoodImageView(url: url, inset: (size * 0.08).rounded())
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(AppColor.separator, lineWidth: 0.5)
            )
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: size, height: size)
                .overlay(placeholderGlyph)
        }
    }

    @ViewBuilder
    private var placeholderGlyph: some View {
        if let glyph = trimmedEmoji {
            Text(glyph)
                .font(.system(size: (size * 0.6).rounded()))
        } else {
            Image(systemName: "fork.knife")
                .font(.system(size: (size * 0.55).rounded(), weight: .medium))
                .foregroundStyle(AppColor.accentCarbs)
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
