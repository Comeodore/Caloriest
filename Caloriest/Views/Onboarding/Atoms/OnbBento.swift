import SwiftUI

struct OnbBento<Content: View>: View {

    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(bentoSurface)
        .directionalBevel(
            cornerRadius: Radius.card,
            highlight: AppColor.Onb.border,
            shadow: AppColor.Onb.borderDark
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .foregroundStyle(AppColor.Onb.text)
    }

    private var bentoSurface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(AppColor.Onb.elevated)
        }
    }
}
