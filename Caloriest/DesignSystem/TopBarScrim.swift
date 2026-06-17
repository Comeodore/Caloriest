import OSLog
import SwiftUI
import UIKit

struct TopBarScrim: View {

    private static let logger: Logger = .caloriest(.appLifecycle)
    private static let tintPeak: CGFloat = 0.4
    private static let heightExtra: CGFloat = 14

    @Environment(\.colorScheme) private var colorScheme

    let topInset: CGFloat

    var body: some View {
        ZStack {
            GradientBlurView(style: blurStyle)

            LinearGradient(
                stops: [
                    Gradient.Stop(color: AppColor.Onb.bg.opacity(Self.tintPeak), location: 0.0),
                    Gradient.Stop(color: AppColor.Onb.bg.opacity(Self.tintPeak), location: 0.7),
                    Gradient.Stop(color: AppColor.Onb.bg.opacity(Self.tintPeak * 0.4), location: 0.88),
                    Gradient.Stop(color: AppColor.Onb.bg.opacity(0.0), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: topInset + Self.heightExtra)
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: .top)
        .onAppear {
            Self.logger.debug("[App] TopBarScrim.appear inset=\(topInset, privacy: .public)")
        }
    }

    private var blurStyle: UIBlurEffect.Style {
        colorScheme == .dark ? .systemMaterialDark : .systemMaterialLight
    }
}

private struct GradientBlurView: UIViewRepresentable {

    var style: UIBlurEffect.Style

    func makeUIView(context: Context) -> Container {
        Container()
    }

    func updateUIView(_ uiView: Container, context: Context) {
        uiView.apply(style: style)
    }

    final class Container: UIView {

        private let effectView = UIVisualEffectView(effect: nil)
        private let gradientMask = CAGradientLayer()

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
            gradientMask.colors = [
                UIColor.white.cgColor,
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor
            ]
            gradientMask.locations = [0.0, 0.7, 1.0]
            gradientMask.startPoint = CGPoint(x: 0.5, y: 0.0)
            gradientMask.endPoint = CGPoint(x: 0.5, y: 1.0)
            effectView.layer.mask = gradientMask
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            gradientMask.frame = effectView.bounds
            CATransaction.commit()
        }

        func apply(style: UIBlurEffect.Style) {
            effectView.effect = UIBlurEffect(style: style)
        }
    }
}
