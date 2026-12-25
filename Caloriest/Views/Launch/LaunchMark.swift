import SwiftUI

struct LaunchMark: View, Animatable {

    let turn: Double
    var turnFinish: Double
    var progress: Double
    let ring: LaunchLanding.Ring?

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(turnFinish, progress) }
        set {
            turnFinish = newValue.first
            progress = newValue.second
        }
    }

    private var face: RingFace {
        ring?.face.grown(fromMark: .mark, progress: progress) ?? .mark(.mark)
    }

    private var shownTurn: Double {
        let finished = max(turnFinish, RingFace.settled(at: progress))
        return turn + (turn.rounded(.up) - turn) * finished
    }

    var body: some View {
        GeometryReader { proxy in
            RingFigure(face: face)
                .rotationEffect(.degrees(360 * shownTurn))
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
