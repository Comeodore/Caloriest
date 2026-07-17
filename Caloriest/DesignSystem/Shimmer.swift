import SwiftUI

nonisolated enum ShimmerTiming {

    static let period: TimeInterval = 1.3
    static let bandWidthFraction: CGFloat = 0.6
    static let overshoot: CGFloat = 1.3

    static func progress(at time: TimeInterval) -> Double {
        guard period > 0 else { return 0 }
        let wrapped = time.truncatingRemainder(dividingBy: period)
        let normalized = wrapped < 0 ? wrapped + period : wrapped
        return normalized / period
    }

    static func bandOffset(
        progress: Double,
        containerWidth: CGFloat,
        overshoot: CGFloat = overshoot
    ) -> CGFloat {
        let phase = progress * 2 - 1
        return CGFloat(phase) * containerWidth * overshoot
    }

    static func bandWidth(containerWidth: CGFloat, fraction: CGFloat = bandWidthFraction) -> CGFloat {
        containerWidth * fraction
    }
}

struct Shimmer: ViewModifier {

    enum ShimmerStyle {
        case gloss
        case onWhite
    }

    var running: Bool = true
    var masksToContent: Bool = true
    var style: ShimmerStyle = .gloss
    var overrideProgress: Double?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        masked(content)
    }

    private var staticProgress: Double? {
        if let overrideProgress { return overrideProgress }
        return nil
    }

    private var gradient: LinearGradient {
        switch style {
        case .gloss: glossGradient
        case .onWhite: onWhiteGradient
        }
    }

    private var glossGradient: LinearGradient {
        if colorScheme == .dark {
            LinearGradient(
                colors: [
                    AppColor.bgTint.opacity(0),
                    AppColor.bgTintStrong.opacity(0.85),
                    AppColor.bgTint.opacity(0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            LinearGradient(
                colors: [
                    Color.white.opacity(0),
                    Color.white.opacity(0.9),
                    Color.white.opacity(0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    private var onWhiteGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.black.opacity(0),
                Color.black.opacity(0.06),
                Color.black.opacity(0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var usesPlusLighter: Bool {
        style == .gloss && colorScheme == .dark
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
                if usesPlusLighter {
                    sweep.allowsHitTesting(false).blendMode(.plusLighter)
                } else {
                    sweep.allowsHitTesting(false)
                }
            }
        }
    }

    @ViewBuilder
    private var sweep: some View {
        if reduceMotion {
            Color.clear
        } else if let staticProgress {
            band(progress: staticProgress)
        } else {
            TimelineView(.animation(minimumInterval: nil, paused: !running)) { context in
                band(progress: ShimmerTiming.progress(at: context.date.timeIntervalSinceReferenceDate))
            }
        }
    }

    private func band(progress: Double) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            gradient
                .frame(width: ShimmerTiming.bandWidth(containerWidth: width))
                .offset(x: ShimmerTiming.bandOffset(progress: progress, containerWidth: width))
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
