import SwiftUI

nonisolated enum UsernamePillState: Equatable {

    case empty

    case checking

    case short

    case invalid

    case available

    case taken
}

struct OnbUsernamePill: View {

    let state: UsernamePillState

    var body: some View {
        if state == .empty {
            EmptyView()
        } else {
            pill
                .id(state)
                .transition(.onbPillFadeUp)
                .animation(AppMotion.standard(duration: AppMotion.Duration.pillFadeUp), value: state)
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
        .modifier(OnbPillDotMotion(isChecking: state == .checking))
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
        case .checking:
            OnbUsernamePillPalette(
                foreground: AppColor.Onb.textTer,
                ring: AppColor.Onb.textTer.opacity(0.22),
                label: "Checking…"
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

private struct OnbPillDotMotion: ViewModifier {

    let isChecking: Bool

    @State private var pulsePhase: Bool = false

    @State private var popPhase: Bool = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(currentScale)
            .opacity(currentOpacity)
            .onAppear { startMotion(reset: true) }
            .onChange(of: isChecking) { _, _ in startMotion(reset: true) }
    }

    private var currentScale: CGFloat {
        if isChecking {
            return pulsePhase ? 1.12 : 1.0
        }
        return popPhase ? 1.0 : 0.7
    }

    private var currentOpacity: Double {
        if isChecking {
            return pulsePhase ? 1.0 : 0.55
        }
        return 1.0
    }

    private func startMotion(reset: Bool) {
        if isChecking {
            popPhase = true
            pulsePhase = false
            withAnimation(
                .easeInOut(duration: AppMotion.Duration.onbPulse)
                    .repeatForever(autoreverses: true)
            ) {
                pulsePhase = true
            }
        } else {
            pulsePhase = false
            if reset {
                popPhase = false
                withAnimation(AppMotion.standard(duration: AppMotion.Duration.usernamePillDotPop)) {
                    popPhase = true
                }
            } else {
                popPhase = true
            }
        }
    }
}

extension AnyTransition {

    static let onbPillFadeUp: AnyTransition = .asymmetric(
        insertion: .modifier(
            active: OnbPillFadeUpModifier(progress: 0),
            identity: OnbPillFadeUpModifier(progress: 1)
        ),
        removal: .identity
    )
}

private struct OnbPillFadeUpModifier: ViewModifier {

    let progress: Double

    func body(content: Content) -> some View {
        content
            .opacity(0.4 + 0.6 * progress)
            .offset(y: (1.0 - progress) * 8)
    }
}
