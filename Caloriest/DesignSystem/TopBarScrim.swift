import OSLog
import SwiftUI

struct TopBarScrim: View {

    private static let logger: Logger = .caloriest(.appLifecycle)
    private static let heightExtra: CGFloat = 8
    private static let stops: [Gradient.Stop] = [
        .init(color: AppColor.Onb.bg.opacity(0.92), location: 0.0),
        .init(color: AppColor.Onb.bg.opacity(0.85), location: 0.45),
        .init(color: AppColor.Onb.bg.opacity(0.55), location: 0.70),
        .init(color: AppColor.Onb.bg.opacity(0.22), location: 0.88),
        .init(color: AppColor.Onb.bg.opacity(0.0), location: 1.0)
    ]

    let topInset: CGFloat

    var body: some View {
        LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
            .frame(height: topInset + Self.heightExtra)
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            .ignoresSafeArea(edges: .top)
            .onAppear {
                Self.logger.debug("[App] TopBarScrim.appear inset=\(topInset, privacy: .public)")
            }
    }
}
