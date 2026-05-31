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
