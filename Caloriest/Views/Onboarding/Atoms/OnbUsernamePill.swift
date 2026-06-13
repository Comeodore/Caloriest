import CaloriestShared
import SwiftUI

struct OnbUsernamePill: View {

    let state: UsernamePillState

    var body: some View {
        Group {
            if state == .empty {
                EmptyView()
            } else {
                pill
                    .id(state)
                    .transition(.onbPillFadeUp)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.Username.pillID(for: state) ?? "")
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.pillFadeUp), value: state)
        .sensoryFeedback(trigger: state) { _, new in
            switch new {
            case .available: .success
            case .taken, .invalid: .warning
            case .short, .empty: nil
            }
        }
    }

    private var pill: some View {
        HStack(spacing: 8) {
            dot
            Text(palette.label)
                .font(AppFont.usernamePillLabel)
                .tracking(-0.08)
                .foregroundStyle(palette.foreground)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .layoutPriority(1)
    }

    private var dot: some View {
        ZStack {
            Circle()
                .fill(palette.ring)
                .frame(width: 16, height: 16)
            Circle()
                .fill(palette.foreground)
                .frame(width: 8, height: 8)
        }
        .modifier(OnbPillDotPop(state: state))
    }

    private var palette: OnbUsernamePillPalette {
        switch state {
        case .empty:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.textTer,
                ring: AppColor.Onb.textTer.opacity(0.22),
                label: ""
            )
        case .available:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.positive,
                ring: AppColor.Onb.positive.opacity(0.22),
                label: "Available"
            )
        case .taken:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.negative,
                ring: AppColor.Onb.negative.opacity(0.22),
                label: "Already taken"
            )
        case .short:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.warn,
                ring: AppColor.Onb.warn.opacity(0.22),
                label: "Too short"
            )
        case .invalid:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.negative,
                ring: AppColor.Onb.negative.opacity(0.22),
                label: "Start with a letter"
            )
        }
    }
}

private struct OnbUsernamePillPalette {

    let foreground: Color
    let ring: Color
    let label: String
}

private struct OnbPillDotPop: ViewModifier {

    let state: UsernamePillState

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.7, trigger: state) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            LinearKeyframe(
                1.06,
                duration: AppMotion.Duration.usernamePillDotPop * 0.6,
                timingCurve: AppMotion.standardCurve
            )
            LinearKeyframe(
                1.0,
                duration: AppMotion.Duration.usernamePillDotPop * 0.4,
                timingCurve: AppMotion.standardCurve
            )
        }
    }
}

extension AnyTransition {

    static let onbPillFadeUp: AnyTransition = .onbFadeUp(rise: 8, minOpacity: 0.4)

    static func onbFadeUp(rise: CGFloat, minOpacity: Double = 0) -> AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: OnbFadeUpModifier(progress: 0, rise: rise, minOpacity: minOpacity),
                identity: OnbFadeUpModifier(progress: 1, rise: rise, minOpacity: minOpacity)
            ),
            removal: .identity
        )
    }
}

struct OnbFadeUpModifier: ViewModifier {

    let progress: Double
    let rise: CGFloat
    let minOpacity: Double

    func body(content: Content) -> some View {
        content
            .opacity(minOpacity + (1.0 - minOpacity) * progress)
            .offset(y: (1.0 - progress) * rise)
    }
}
