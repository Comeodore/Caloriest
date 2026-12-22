import SwiftUI

@Observable
final nonisolated class DayDrag {

    private static let followedShare: CGFloat = 0.4

    private(set) var offset: CGFloat = 0

    func follow(_ distance: CGFloat) {
        offset = distance * Self.followedShare
    }

    func release() {
        offset = 0
    }
}

struct DayDragOffset: ViewModifier {

    let drag: DayDrag

    func body(content: Content) -> some View {
        content.offset(x: drag.offset)
    }
}
