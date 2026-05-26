import SwiftUI

struct ActionChip<Icon: View>: View {

    let label: String
    let tint: Color
    let onTap: () -> Void
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(0.12))
                    icon()
                }
                .frame(width: 36, height: 36)
                Text(label)
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .contentShape(RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(actionChipSurface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous))
    }

    private var actionChipSurface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous)
                .fill(AppColor.bgElevated)
        }
        .directionalBevel(
            cornerRadius: Radius.actionChip,
            highlight: AppColor.borderGlass,
            shadow: AppColor.borderGlassDark
        )
    }
}
