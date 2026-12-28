import SwiftUI

struct DisclosureTitle: View {

    let title: Text
    let isOpen: Bool
    var isCollapsible: Bool = true

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            title
                .font(AppFont.title2)
                .kerning(0.35)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
            if isCollapsible {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
                    .rotationEffect(.degrees(isOpen ? 0 : -90))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.chevronRotate),
                        value: isOpen
                    )
            }
        }
    }
}
