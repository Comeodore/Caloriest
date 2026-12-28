import SwiftUI

struct FieldsKeyboardBar: View {

    let onNext: (() -> Void)?
    let onHideKeyboard: () -> Void

    var body: some View {
        KeyboardBar(isTyping: true, onHideKeyboard: onHideKeyboard) {
            if let onNext {
                Button(action: onNext) {
                    Text("Next")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, 24)
                        .frame(height: 48)
                        .floatingSurface(Capsule())
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: onNext == nil)
    }
}
