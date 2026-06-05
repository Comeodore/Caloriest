import SwiftUI

struct LaunchRing: View {

    var size: CGFloat = 130
    var sweep: CGFloat = LaunchRingGeometry.defaultSweep

    private var geometry: LaunchRingGeometry {
        LaunchRingGeometry(size: size, sweep: sweep)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppColor.Launch.track, lineWidth: geometry.scaledStroke)
                .frame(width: geometry.scaledRadius * 2, height: geometry.scaledRadius * 2)

            Circle()
                .trim(from: 0, to: geometry.trimEnd)
                .stroke(
                    AppColor.Launch.ringArc,
                    style: StrokeStyle(lineWidth: geometry.scaledStroke, lineCap: .round)
                )
                .frame(width: geometry.scaledRadius * 2, height: geometry.scaledRadius * 2)
                .rotationEffect(.degrees(geometry.arcRotationDegrees))

            Circle()
                .fill(AppColor.Launch.endDot)
                .frame(width: geometry.dotRadius * 2, height: geometry.dotRadius * 2)
                .offset(
                    x: geometry.scaledDotPoint.x - geometry.scaledCenter.x,
                    y: geometry.scaledDotPoint.y - geometry.scaledCenter.y
                )
        }
        .frame(width: size, height: size)
    }
}
