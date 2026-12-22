import SwiftUI

struct OnbCta: View {

    let title: LocalizedStringKey
    let missing: LocalizedStringKey?
    let isBusy: Bool
    let onTap: () -> Void

    init(
        _ title: LocalizedStringKey,
        missing: LocalizedStringKey? = nil,
        isBusy: Bool = false,
        onTap: @escaping () -> Void
    ) {
        self.title = title
        self.missing = missing
        self.isBusy = isBusy
        self.onTap = onTap
    }

    private var disabled: Bool {
        isBusy || missing != nil
    }

    var body: some View {
        Button(action: handleTap) {
            Text(missing ?? title)
                .font(AppFont.headline)
                .tracking(-0.43)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(OnbCtaButtonStyle(disabled: disabled))
        .disabled(disabled)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 18)
    }

    private func handleTap() {
        onTap()
    }
}

private struct OnbCtaButtonStyle: ButtonStyle {

    let disabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(disabled ? AppColor.Onb.text : .white)
            .background(disabled ? AppColor.Onb.tintStrong : AppColor.Onb.cta, in: Capsule())
            .shadow(
                color: disabled ? .clear : AppColor.Onb.ctaShadow,
                radius: 20,
                x: 0,
                y: 10
            )
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: disabled ? 1.0 : 0.85,
                pressedScale: disabled ? 1.0 : 0.98,
                duration: 0.14
            )
            .animation(AppMotion.ease(duration: 0.22), value: disabled)
    }
}
