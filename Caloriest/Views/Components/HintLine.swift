import SwiftUI
import UIKit

@MainActor
final class HintLine {

    private static let usualTop: CGFloat = 16

    weak var screen: UIView?
    weak var barButton: UIView?

    nonisolated init() {}

    var barTop: CGFloat {
        guard let screen, let barButton, barButton.window != nil else { return Self.usualTop }
        let button = barButton.convert(barButton.bounds, to: screen)
        return button.midY - SheetHeader.barHeight / 2
    }
}

struct HintLineReader: UIViewRepresentable {

    let onMake: (UIView) -> Void

    func makeUIView(context _: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        onMake(view)
        return view
    }

    func updateUIView(_: UIView, context _: Context) {}
}
