import SwiftUI

struct OnbBackChevron: View {

    let onTap: () -> Void

    @State private var pressed: Bool = false

    var body: some View {
        Button(action: onTap) {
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
            .contentShape(Rectangle().inset(by: -3))
        }
        .buttonStyle(.plain)
        .scaleEffect(pressed ? 0.92 : 1.0)
        .animation(AppMotion.ease(duration: AppMotion.Duration.backButtonPress), value: pressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
        .accessibilityLabel(Text("Back"))
    }
}
