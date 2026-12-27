import SwiftUI

extension View {

    func launchLandingSpot(face: RingFace) -> some View {
        modifier(LaunchLandingSpot(face: face))
    }
}

private struct LaunchLandingSpot: ViewModifier {

    let face: RingFace

    @Environment(LaunchCoordinator.self) private var launch
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .transaction { $0.animation = nil } body: { $0.opacity(launch.landing.ring == nil ? 1 : 0) }
            .onGeometryChange(for: LaunchLanding.Ring?.self) { [isWanted = launch.landing != .none] proxy in
                guard isWanted else { return nil }
                let frame = proxy.frame(in: .global)
                return LaunchLanding.Ring(id: id, center: CGPoint(x: frame.midX, y: frame.midY), face: face)
            } action: { ring in
                if let ring { launch.land(on: ring) }
            }
    }
}
