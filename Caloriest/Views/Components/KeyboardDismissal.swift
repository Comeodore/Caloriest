import SwiftUI
import UIKit

@MainActor
enum Keyboard {

    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

struct KeyboardDismissLayer<Backdrop: View>: View {

    let backdrop: Backdrop
    var onTap: () -> Void = Keyboard.dismiss

    var body: some View {
        backdrop
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
    }
}
