import SwiftUI

struct Shimmer: ViewModifier {

    var running: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if running {
                    sweep.allowsHitTesting(false)
                }
            }
            .mask(content)
            .onAppear(perform: syncAnimation)
            .onChange(of: running) { _, _ in syncAnimation() }
    }

    private var sweep: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            LinearGradient(
                colors: sweepColors,
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width * 0.6)
            .offset(x: phase * width * 1.3)
            .blendMode(sweepBlend)
        }
    }

    private var sweepColors: [Color] {
        if colorScheme == .dark {
            return [
                AppColor.bgTint.opacity(0),
                AppColor.bgTintStrong.opacity(0.85),
                AppColor.bgTint.opacity(0)
            ]
        }
        return [
            Color.black.opacity(0),
            Color.black.opacity(0.45),
            Color.black.opacity(0)
        ]
    }

    private var sweepBlend: BlendMode {
        colorScheme == .dark ? .plusLighter : .normal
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
