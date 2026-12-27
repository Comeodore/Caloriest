import SwiftUI
import UIKit

struct CountingNumber: Animatable, ViewModifier {

    var value: Double
    let format: (Double) -> String
    let font: Font
    let color: Color
    let kerning: CGFloat
    var opticalFont: UIFont?

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func body(content: Content) -> some View {
        let text = format(value)
        Text(text)
            .font(font)
            .kerning(kerning)
            .foregroundStyle(color)
            .monospacedDigit()
            .offset(x: opticalFont?.opticalShift(of: text) ?? 0)
    }
}

struct AnimatedNumber: View {

    let value: Double
    let animation: Animation
    let format: (Double) -> String
    let font: Font
    let color: Color
    let kerning: CGFloat
    let opticalFont: UIFont?

    init(
        value: Double,
        animation: Animation = AppMotion.countTween,
        font: Font,
        color: Color = AppColor.textPrimary,
        kerning: CGFloat = 0,
        opticalFont: UIFont? = nil,
        format: @escaping (Double) -> String
    ) {
        self.value = value
        self.animation = animation
        self.font = font
        self.color = color
        self.kerning = kerning
        self.opticalFont = opticalFont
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
                    kerning: kerning,
                    opticalFont: opticalFont
                )
            )
            .fixedSize()
            .animation(animation, value: value)
    }
}
