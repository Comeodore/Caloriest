import SwiftUI

struct AnimatedCountLabel: View {

    let text: String
    let font: Font
    let color: Color
    var kerning: CGFloat = 0

    private static let halfSwap = AppMotion.standard(duration: AppMotion.Duration.countLabelSlide / 2)

    var body: some View {
        Text(text)
            .kerning(kerning)
            .hidden()
            .overlay(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Text(text)
                        .kerning(kerning)
                        .id(text)
                        .transition(
                            .asymmetric(
                                insertion: .offset(y: 9).combined(with: .opacity)
                                    .animation(Self.halfSwap.delay(AppMotion.Duration.countLabelSlide / 2)),
                                removal: .offset(y: -9).combined(with: .opacity)
                                    .animation(Self.halfSwap)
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
