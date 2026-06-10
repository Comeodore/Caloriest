import SwiftUI

struct TopScrollEdgeFade: ViewModifier {

    static let blurFraction: CGFloat = 0.78
    static let extentBelowInset: CGFloat = 12

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            TopScrollEdgeFadeStrip()
        }
    }
}

private struct TopScrollEdgeFadeStrip: View {

    var body: some View {
        GeometryReader { proxy in
            let stripHeight = proxy.safeAreaInsets.top + TopScrollEdgeFade.extentBelowInset
            ZStack {
                OnbBackdropBlurView(fractionComplete: TopScrollEdgeFade.blurFraction)
                    .mask(
                        LinearGradient(
                            stops: [
                                Gradient.Stop(color: .white, location: 0.0),
                                Gradient.Stop(color: .white, location: 0.72),
                                Gradient.Stop(color: .white.opacity(0.5), location: 0.88),
                                Gradient.Stop(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                LinearGradient(
                    stops: [
                        Gradient.Stop(color: AppColor.Onb.bg.opacity(0.32), location: 0.0),
                        Gradient.Stop(color: AppColor.Onb.bg.opacity(0.30), location: 0.6),
                        Gradient.Stop(color: AppColor.Onb.bg.opacity(0.20), location: 0.85),
                        Gradient.Stop(color: AppColor.Onb.bg.opacity(0.0), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(height: stripHeight)
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        }
    }
}

extension View {

    func topScrollEdgeFade() -> some View {
        modifier(TopScrollEdgeFade())
    }
}
