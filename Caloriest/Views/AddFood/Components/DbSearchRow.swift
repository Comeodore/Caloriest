import SwiftUI

struct DbSearchRow: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppColor.accentCarbs)
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white)
                }
                .frame(width: 48, height: 48)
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
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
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
    }
}
