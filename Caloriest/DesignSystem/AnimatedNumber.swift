import SwiftUI

struct CountingNumber: Animatable, ViewModifier {

    var value: Double
    let format: (Double) -> String
    let font: Font
    let color: Color
    let kerning: CGFloat

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func body(content: Content) -> some View {
        Text(format(value))
            .font(font)
            .kerning(kerning)
            .foregroundStyle(color)
            .monospacedDigit()
    }
}

struct AnimatedNumber: View {

    let value: Double
    let animation: Animation
    let format: (Double) -> String
    let font: Font
    let color: Color
    let kerning: CGFloat

    init(
        value: Double,
        animation: Animation = AppMotion.countTween,
        font: Font,
        color: Color = AppColor.textPrimary,
        kerning: CGFloat = 0,
        format: @escaping (Double) -> String
    ) {
        self.value = value
        self.animation = animation
        self.font = font
        self.color = color
        self.kerning = kerning
        self.format = format
    }

    var body: some View {
        Color.clear
            .modifier(
                CountingNumber(
                    value: value,
                    format: format,
                    font: font,
                    color: color,
                    kerning: kerning
                )
            )
            .fixedSize()
            .animation(animation, value: value)
    }
}
