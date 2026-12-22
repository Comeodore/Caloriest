import SwiftUI

struct KeyboardDismissButton: View {

    let visible: Bool
    let onTap: () -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            if visible {
                HideKeyboardButton(onTap: onTap)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .padding(.trailing, 16)
        .padding(.bottom, 12)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: visible)
    }
}
