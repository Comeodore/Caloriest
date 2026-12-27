import SwiftUI

struct LaunchSpinner: UIViewRepresentable {

    let since: CFTimeInterval
    let turns: Int?

    static func turnsStarted(since start: CFTimeInterval) -> Int {
        max(1, Int(((CACurrentMediaTime() - start) / AppMotion.Duration.launchSpin).rounded(.up)))
    }

    static func timeLeft(of turns: Int, since start: CFTimeInterval) -> Double {
        max(0, start + Double(turns) * AppMotion.Duration.launchSpin - CACurrentMediaTime())
    }

    func makeUIView(context _: Context) -> UIView {
        let view = UIHostingConfiguration { RingFigure(face: .mark(.mark)) }
            .margins(.all, 0)
            .makeContentView()
        view.backgroundColor = .clear
        view.layer.add(rotation, forKey: "spin")
        return view
    }

    func updateUIView(_ view: UIView, context _: Context) {
        view.layer.add(rotation, forKey: "spin")
    }

    private var rotation: CABasicAnimation {
        let rotation = CABasicAnimation(keyPath: "transform.rotation.z")
        rotation.fromValue = 0
        rotation.toValue = 2 * Double.pi
        rotation.duration = AppMotion.Duration.launchSpin
        rotation.timingFunction = AppMotion.Launch.spinTiming
        rotation.repeatCount = turns.map(Float.init) ?? .infinity
        rotation.fillMode = .forwards
        rotation.beginTime = since
        rotation.isRemovedOnCompletion = false
        return rotation
    }
}
