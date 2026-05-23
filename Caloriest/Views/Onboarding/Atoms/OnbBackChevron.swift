import SwiftUI

struct OnbBackChevron: View {

    let onTap: () -> Void

    var disabled: Bool = false

    @State private var tapCount: Int = 0

    var body: some View {
        Button(action: handleTap) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                Circle()
                    .fill(AppColor.Onb.elevated)
                ChevronLeftIcon(size: 17, color: AppColor.Onb.text)
            }
            .frame(width: 38, height: 38)
            .directionalBevel(
                highlight: AppColor.Onb.border,
                shadow: AppColor.Onb.borderDark
            )
            .shadow(color: AppColor.Onb.elevationShadow, radius: 2, x: 0, y: 1)
            .opacity(disabled ? 0.45 : 1.0)
        }
        .buttonStyle(OnbBackChevronStyle())
        .disabled(disabled)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .accessibilityLabel(Text("Back"))
    }

    private func handleTap() {
        tapCount += 1
        onTap()
    }
}

private struct OnbBackChevronStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(AppMotion.ease(duration: AppMotion.Duration.backButtonPress), value: configuration.isPressed)
    }
}
