import SwiftUI

struct DbSearchRow: View {

    let query: String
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
                title
                    .font(AppFont.rowTitle)
                    .kerning(-0.2)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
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

    private var title: Text {
        guard let typed = query.trimmedNonEmpty else { return Text("Search online") }
        return Text("Search online for “\(typed)”")
    }
}
