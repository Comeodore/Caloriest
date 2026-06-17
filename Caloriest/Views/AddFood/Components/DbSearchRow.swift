import SwiftUI

struct DbSearchRow: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(AppColor.accentCarbs)
                    MagnifyingGlassIcon(size: 18, color: .white)
                }
                .frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Search online")
                        .font(.system(size: 14.5, weight: .semibold, design: .default))
                        .kerning(-0.2)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Online results and Gemini suggestion")
                        .font(AppFont.caption1)
                        .foregroundStyle(AppColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ChevronRightIcon(size: 15, color: AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous)
                .fill(AppColor.bgElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous)
                        .fill(AppColor.accentCarbs.opacity(0.12))
                )
                .directionalBevel(
                    cornerRadius: Radius.actionChip,
                    highlight: AppColor.borderGlass,
                    shadow: AppColor.borderGlassDark
                )
        )
        .accessibilityIdentifier("addFoodSheet.dbSearchRow")
    }
}
