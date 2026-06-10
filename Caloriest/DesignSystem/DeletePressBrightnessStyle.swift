import SwiftUI

struct DeletePressBrightnessStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .colorMultiply(Color(white: configuration.isPressed ? 0.9 : 1.0))
            .animation(.easeInOut(duration: AppMotion.Duration.deleteBrightness), value: configuration.isPressed)
    }
}
