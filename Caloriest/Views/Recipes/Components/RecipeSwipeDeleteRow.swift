import SwiftUI

struct RecipeSwipeDeleteRow<Content: View>: View {

    let onDelete: () -> Void
    let onTap: () -> Void
    var swipeEnabled: Bool = true
    let isDeleted: Bool
    @ViewBuilder let content: () -> Content

    @State private var swipe = RowSwipe()

    var body: some View {
        content()
            .background(AppColor.rowSolid)
            .overlay {
                if #unavailable(iOS 27.0), swipeEnabled, !isDeleted {
                    PassthroughRowSwipeRecognizer(onChanged: $swipe.follow, onEnded: $swipe.settle)
                        .allowsHitTesting(false)
                }
            }
            .simultaneousGesture(
                TapGesture().onEnded {
                    $swipe.tap(onTap)
                }
            )
            .swipeToDelete($swipe, isEnabled: swipeEnabled, onDelete: onDelete)
    }
}
