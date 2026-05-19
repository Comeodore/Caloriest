import SwiftUI

struct OnbBento<Content: View>: View {

    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(bentoSurface)
        .overlay(bentoInsetBorderHighlight)
        .overlay(bentoInsetBorderShadow)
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

    private var bentoInsetBorderHighlight: some View {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            .inset(by: 0.5)
            .strokeBorder(AppColor.Onb.border, lineWidth: 1)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.5),
                        .init(color: .clear, location: 0.5)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }

    private var bentoInsetBorderShadow: some View {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            .inset(by: 0.5)
            .strokeBorder(AppColor.Onb.borderDark, lineWidth: 1)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.5),
                        .init(color: .black, location: 0.5),
                        .init(color: .black, location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }
}
