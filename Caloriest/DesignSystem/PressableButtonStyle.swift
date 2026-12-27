import SwiftUI

private struct PressTransform: ViewModifier {

    let isPressed: Bool
    let restingOpacity: Double
    let pressedOpacity: Double
    let restingScale: CGFloat
    let pressedScale: CGFloat
    let duration: Double

    func body(content: Content) -> some View {
        content
            .opacity(isPressed ? pressedOpacity : restingOpacity)
            .scaleEffect(isPressed ? pressedScale : restingScale)
            .animation(AppMotion.ease(duration: duration), value: isPressed)
    }
}

extension View {

    func pressTransform(
        isPressed: Bool,
        restingOpacity: Double,
        pressedOpacity: Double,
        restingScale: CGFloat = 1.0,
        pressedScale: CGFloat,
        duration: Double
    ) -> some View {
        modifier(
            PressTransform(
                isPressed: isPressed,
                restingOpacity: restingOpacity,
                pressedOpacity: pressedOpacity,
                restingScale: restingScale,
                pressedScale: pressedScale,
                duration: duration
            )
        )
    }
}

struct RowHighlightPressStyle: ButtonStyle {

    var held: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let lit = configuration.isPressed || held
        configuration.label
            .background(AppColor.bgTint.opacity(lit ? 1 : 0))
            .animation(lit ? nil : AppMotion.ease(duration: AppMotion.Duration.rowHighlightFade), value: lit)
    }
}

private struct TapHighlight: ViewModifier {

    let taps: Int

    @State private var lit = false

    func body(content: Content) -> some View {
        content
            .overlay {
                AppColor.bgTint
                    .opacity(lit ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .animation(lit ? nil : AppMotion.ease(duration: AppMotion.Duration.rowHighlightFade), value: lit)
            .onChange(of: taps) {
                lit = true
                Task {
                    try? await Task.sleep(for: .seconds(AppMotion.Duration.rowHighlightHold))
                    lit = false
                }
            }
    }
}

extension View {

    func tapHighlight(taps: Int) -> some View {
        modifier(TapHighlight(taps: taps))
    }
}

struct ScalePressStyle: ButtonStyle {

    var pressedScale: CGFloat = 0.95
    var pressedOpacity: Double = 0.72

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1,
                pressedOpacity: pressedOpacity,
                pressedScale: pressedScale,
                duration: AppMotion.Duration.pressScale
            )
    }
}

extension ButtonStyle where Self == RowHighlightPressStyle {

    static var rowHighlight: RowHighlightPressStyle {
        RowHighlightPressStyle()
    }
}

extension ButtonStyle where Self == ScalePressStyle {

    static var scalePress: ScalePressStyle {
        ScalePressStyle()
    }

    static var dimPress: ScalePressStyle {
        ScalePressStyle(pressedScale: 1, pressedOpacity: 0.5)
    }
}
