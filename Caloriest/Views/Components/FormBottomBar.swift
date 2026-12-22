import SwiftUI

extension View {

    func formBottomBar(isShown: Bool = true, @ViewBuilder bar: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if isShown {
                bar()
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isShown)
    }
}
