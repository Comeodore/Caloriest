import SwiftUI

struct RecipeSwipeDeleteRow<Content: View>: View {

    let onDelete: () -> Void
    let onTap: () -> Void
    var swipeEnabled: Bool = true
    var highlightsTap: Bool = false
    @ViewBuilder let content: () -> Content

    @State private var swipe = RowSwipe()
    @State private var taps: Int = 0

    var body: some View {
        content()
            .background(AppColor.bgElevated)
            .tapHighlight(taps: taps)
            .simultaneousGesture(
                TapGesture().onEnded {
                    $swipe.tap {
                        if highlightsTap { taps += 1 }
                        onTap()
                    }
                }
            )
            .swipeToDelete($swipe, isEnabled: swipeEnabled, onDelete: onDelete)
    }
}
