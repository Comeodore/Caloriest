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
                Circle()
                    .inset(by: 0.5)
                    .strokeBorder(AppColor.Onb.border, lineWidth: 1)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0.0),
                                .init(color: .black, location: 0.5),
                                .init(color: .clear, location: 0.5)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .inset(by: 0.5)
                    .strokeBorder(AppColor.Onb.borderDark, lineWidth: 1)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.5),
                                .init(color: .black, location: 0.5),
                                .init(color: .black, location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                ChevronLeftIcon(size: 17, color: AppColor.Onb.text)
            }
            .frame(width: 38, height: 38)
            .shadow(color: AppColor.Onb.elevationShadow, radius: 2, x: 0, y: 1)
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
