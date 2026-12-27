import SwiftUI

private struct StaggeredRise: ViewModifier {

    let shown: Bool
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .animation(reduceMotion ? nil : AppMotion.staggeredRise(order), value: shown)
    }
}

extension View {

    func staggeredRise(_ shown: Bool, order: Int) -> some View {
        modifier(StaggeredRise(shown: shown, order: order))
    }
}
