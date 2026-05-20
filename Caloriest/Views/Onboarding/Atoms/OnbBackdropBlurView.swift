import SwiftUI
import UIKit

struct OnbBackdropBlurView: UIViewRepresentable {

    var fractionComplete: CGFloat

    var style: UIBlurEffect.Style = .systemUltraThinMaterial

    func makeUIView(context: Context) -> Container {
        Container()
    }

    func updateUIView(_ uiView: Container, context: Context) {
        uiView.apply(style: style, fractionComplete: fractionComplete)
    }

    final class Container: UIView {

        private let effectView = UIVisualEffectView(effect: nil)

        private var animator: UIViewPropertyAnimator?

        override init(frame: CGRect) {
            super.init(frame: frame)
            effectView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(effectView)
            NSLayoutConstraint.activate([
                effectView.topAnchor.constraint(equalTo: topAnchor),
                effectView.bottomAnchor.constraint(equalTo: bottomAnchor),
                effectView.leadingAnchor.constraint(equalTo: leadingAnchor),
                effectView.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func apply(style: UIBlurEffect.Style, fractionComplete: CGFloat) {
            animator?.stopAnimation(true)
            animator?.finishAnimation(at: .current)
            effectView.effect = nil
            let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [weak effectView] in
                effectView?.effect = UIBlurEffect(style: style)
            }
            animator.fractionComplete = fractionComplete
            animator.pausesOnCompletion = true
            self.animator = animator
        }

        deinit {
            animator?.stopAnimation(true)
            animator?.finishAnimation(at: .current)
        }
    }
}
