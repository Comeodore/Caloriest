import SwiftUI

struct HideKeyboardButton: View {

    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HideKeyboardIcon()
                .frame(width: 48, height: 48)
                .floatingSurface(Circle())
        }
        .buttonStyle(.plain)
    }
}
