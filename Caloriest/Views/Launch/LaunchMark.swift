import SwiftUI

struct LaunchMark: View, Animatable {

    var progress: Double
    let ring: LaunchLanding.Ring?

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private var face: RingFace {
        ring?.face.grown(fromMark: .mark, progress: progress) ?? .mark(.mark)
    }

    var body: some View {
        GeometryReader { proxy in
            RingFigure(face: face)
                .frame(width: LaunchRingGeometry.mark.size, height: LaunchRingGeometry.mark.size)
                .position(position(in: proxy))
        }
    }

    private func position(in proxy: GeometryProxy) -> CGPoint {
        let start = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
        guard let ring else { return start }
        let origin = proxy.frame(in: .global).origin
        return CGPoint(
            x: start.x + (ring.center.x - origin.x - start.x) * progress,
            y: start.y + (ring.center.y - origin.y - start.y) * progress
        )
    }
}
