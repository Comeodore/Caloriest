import SwiftUI

struct LaunchSpinner: UIViewRepresentable {

    let since: CFTimeInterval

    static func turn(since start: CFTimeInterval) -> Double {
        let revolutions = (CACurrentMediaTime() - start) / AppMotion.Duration.launchSpin
        return AppMotion.Launch.spinCurve.value(at: revolutions.truncatingRemainder(dividingBy: 1))
    }

    func makeUIView(context _: Context) -> UIView {
        let view = UIHostingConfiguration { RingFigure(face: .mark(.mark)) }
            .margins(.all, 0)
            .makeContentView()
        view.backgroundColor = .clear
        view.layer.add(rotation, forKey: "spin")
        return view
    }

    func updateUIView(_: UIView, context _: Context) {}

    private var rotation: CABasicAnimation {
        let rotation = CABasicAnimation(keyPath: "transform.rotation.z")
        rotation.fromValue = 0
        rotation.toValue = 2 * Double.pi
        rotation.duration = AppMotion.Duration.launchSpin
        rotation.timingFunction = AppMotion.Launch.spinTiming
        rotation.repeatCount = .infinity
        rotation.beginTime = since
        rotation.isRemovedOnCompletion = false
        return rotation
    }
}
