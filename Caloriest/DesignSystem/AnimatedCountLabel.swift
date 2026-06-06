import SwiftUI

struct AnimatedCountLabel: View {

    let text: String
    let font: Font
    let color: Color

    var body: some View {
        Text(text)
            .hidden()
            .overlay(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Text(text)
                        .id(text)
                        .transition(
                            .asymmetric(
                                insertion: .offset(y: 9).combined(with: .opacity),
                                removal: .offset(y: -9).combined(with: .opacity)
                            )
                        )
                }
            }
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
            .fixedSize()
            .animation(AppMotion.standard(duration: AppMotion.Duration.countLabelSlide), value: text)
    }
}
