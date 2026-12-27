import SwiftUI

struct KeyboardBar<Main: View>: View {

    let isTyping: Bool
    var onHideKeyboard: () -> Void = Keyboard.dismiss
    @ViewBuilder let main: () -> Main

    var body: some View {
        HStack(spacing: 10) {
            main()
            if isTyping {
                HideKeyboardButton(onTap: onHideKeyboard)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isTyping)
    }
}

extension KeyboardBar where Main == Spacer {

    init(isTyping: Bool, onHideKeyboard: @escaping () -> Void = Keyboard.dismiss) {
        self.init(isTyping: isTyping, onHideKeyboard: onHideKeyboard) { Spacer(minLength: 0) }
    }
}
