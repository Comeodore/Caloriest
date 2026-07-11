import SwiftUI

struct Shimmer: ViewModifier {

    var running: Bool = true
    var masksToContent: Bool = true

    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        masked(content)
            .onAppear(perform: syncAnimation)
            .onChange(of: running) { _, _ in syncAnimation() }
    }

    @ViewBuilder
    private func masked(_ content: Content) -> some View {
        if masksToContent {
            overlaid(content).mask(content)
        } else {
            overlaid(content)
        }
    }

    private func overlaid(_ content: Content) -> some View {
        content.overlay {
            if running {
                sweep.allowsHitTesting(false)
            }
        }
    }

    private var sweep: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            LinearGradient(
                colors: [
                    AppColor.bgTint.opacity(0),
                    AppColor.bgTintStrong.opacity(0.85),
                    AppColor.bgTint.opacity(0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width * 0.6)
            .offset(x: phase * width * 1.3)
            .blendMode(.plusLighter)
        }
    }

    private func syncAnimation() {
        guard !UITestEnvironment.shouldDisableAnimations else {
            phase = running ? -1 : 1
            return
        }
        if running {
            phase = -1
            withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) {
                phase = 1
            }
        } else {
            withAnimation(.linear(duration: 0)) {
                phase = 1
            }
        }
    }
}

struct ConditionalShimmer: ViewModifier {

    let active: Bool

    func body(content: Content) -> some View {
        content.modifier(Shimmer(running: active))
    }
}

extension View {

    func shimmering() -> some View {
        modifier(Shimmer())
    }
}
