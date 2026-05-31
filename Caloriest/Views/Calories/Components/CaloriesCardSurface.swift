import SwiftUI

struct CaloriesCardSurface<Content: View>: View {

    var radius: CGFloat = Radius.card
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        GlassSurface(radius: radius, padding: padding, content: content)
    }
}
