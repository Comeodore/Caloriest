import SwiftUI

extension View {

    func contextMenuLiftShape(_ radius: CGFloat = Radius.contextMenuLift) -> some View {
        contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}
