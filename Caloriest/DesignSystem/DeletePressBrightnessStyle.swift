import SwiftUI

struct DeletePressBrightnessStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? 0.14 : 0)
            .animation(.easeInOut(duration: AppMotion.Duration.deleteBrightness), value: configuration.isPressed)
    }
}
