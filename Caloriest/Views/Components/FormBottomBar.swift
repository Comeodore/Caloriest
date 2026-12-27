import SwiftUI

private enum BarMetrics {

    static let topPadding: CGFloat = 14
}

private extension View {

    func barPadding() -> some View {
        padding(.horizontal, 16)
            .padding(.bottom, 10)
    }
}

extension View {

    func formBottomBar(@ViewBuilder bar: () -> some View) -> some View {
        environment(\.isAboveFormBar, true)
            .edgeFade(bottom: .behindButton(gap: BarMetrics.topPadding))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bar()
                    .barPadding()
                    .background {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {}
                            .ignoresSafeArea(edges: .bottom)
                    }
                    .padding(.top, BarMetrics.topPadding)
            }
    }

    func floatingBar(isShown: Bool, @ViewBuilder bar: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if isShown {
                bar()
                    .barPadding()
                    .padding(.top, BarMetrics.topPadding)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isShown)
    }
}
