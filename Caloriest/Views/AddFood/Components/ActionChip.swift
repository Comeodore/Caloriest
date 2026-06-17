import SwiftUI

struct ActionChip<Icon: View>: View {

    let label: String
    let sub: String?
    let tint: Color
    let onTap: () -> Void
    @ViewBuilder let icon: () -> Icon

    init(
        label: String,
        sub: String? = nil,
        tint: Color,
        onTap: @escaping () -> Void,
        @ViewBuilder icon: @escaping () -> Icon
    ) {
        self.label = label
        self.sub = sub
        self.tint = tint
        self.onTap = onTap
        self.icon = icon
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tint.opacity(0.12))
                    icon()
                }
                .frame(width: 30, height: 30)
                VStack(spacing: 1) {
                    Text(label)
                        .font(AppFont.chipLabel)
                        .foregroundStyle(AppColor.textPrimary)
                        .minimumScaleFactor(0.8)
                    if let sub {
                        Text(sub)
                            .font(.system(size: 11, weight: .regular, design: .default))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 8)
            .contentShape(RoundedRectangle(cornerRadius: Radius.actionChip, style: .continuous))
        }
        .buttonStyle(.plain)
        .glassSurfaceBackground(radius: Radius.actionChip)
    }
}
