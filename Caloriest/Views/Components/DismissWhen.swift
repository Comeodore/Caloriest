import SwiftUI

extension View {

    // A page that reads `dismiss` itself and has a `navigationDestination` freezes iOS 18 when it opens the next page.
    func dismiss(when isGone: Bool) -> some View {
        modifier(DismissWhen(isGone: isGone))
    }
}

private struct DismissWhen: ViewModifier {

    let isGone: Bool

    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content.onChange(of: isGone) { _, isGone in
            if isGone { dismiss() }
        }
    }
}
