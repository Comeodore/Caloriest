import CaloriestShared
import SwiftUI

struct NewRecipeCTA: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                plusBadge
                VStack(alignment: .leading, spacing: 1) {
                    Text("New recipe")
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Build a dish from ingredients")
                        .font(.system(size: 11.5, weight: .regular))
                        .kerning(-0.05)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ChevronRightIcon(size: 15, color: AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(NewRecipeCTAPressStyle())
        .accessibilityLabel("New recipe")
        .accessibilityIdentifier(AccessibilityID.Recipes.newRecipeCTA)
    }

    private var plusBadge: some View {
        RoundedRectangle(cornerRadius: Radius.recipeEmojiChip, style: .continuous)
            .fill(AppColor.accentCarbs)
            .frame(width: 34, height: 34)
            .shadow(color: AppColor.accentCarbs.opacity(0.4), radius: 8, x: 0, y: 2)
            .overlay(PlusIcon(size: 20, color: .white))
    }
}

private struct NewRecipeCTAPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                LinearGradient(
                    colors: [
                        AppColor.accentCarbs.opacity(0.12),
                        AppColor.accentCarbs.opacity(0.07)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .background(
                RoundedRectangle(cornerRadius: Radius.recipeCta, style: .continuous)
                    .fill(AppColor.bgElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.recipeCta, style: .continuous)
                    .strokeBorder(AppColor.accentCarbs.opacity(0.28), lineWidth: 0.5)
            )
            .directionalBevel(
                cornerRadius: Radius.recipeCta,
                highlight: AppColor.borderGlass,
                shadow: AppColor.borderGlassDark
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.recipeCta, style: .continuous))
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 0.85,
                pressedScale: 0.99,
                duration: 0.14
            )
    }
}
