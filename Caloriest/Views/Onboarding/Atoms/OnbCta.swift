import OSLog
import SwiftUI

struct OnbCta: View {

    let title: String

    let disabled: Bool

    let onTap: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    init(_ title: String, disabled: Bool = false, onTap: @escaping () -> Void) {
        self.title = title
        self.disabled = disabled
        self.onTap = onTap
    }

    var body: some View {
        Button(action: handleTap) {
            Text(title)
                .font(AppFont.headline)
                .tracking(-0.43)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
        }
        .buttonStyle(OnbCtaButtonStyle(disabled: disabled))
        .disabled(disabled)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 18)
    }

    private func handleTap() {
        Self.logger.info("Onb.cta tap title=\(title, privacy: .public)")
        Haptics.impact(.light)
        onTap()
    }
}

private struct OnbCtaButtonStyle: ButtonStyle {

    let disabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(AppColor.Onb.cta, in: Capsule())
            .shadow(
                color: shadowColor(pressed: configuration.isPressed),
                radius: 20,
                x: 0,
                y: 10
            )
            .opacity(opacityFor(pressed: configuration.isPressed))
            .scaleEffect(configuration.isPressed && !disabled ? 0.98 : 1.0)
            .animation(AppMotion.ease(duration: 0.14), value: configuration.isPressed)
    }

    private func shadowColor(pressed: Bool) -> Color {
        if disabled { return .clear }
        return AppColor.Onb.ctaShadow
    }

    private func opacityFor(pressed: Bool) -> Double {
        if disabled { return 0.45 }
        return pressed ? 0.85 : 1.0
    }
}
