import SwiftUI

struct ScanBackdrop: View {

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.12, blue: 0.26),
                    Color(red: 0.02, green: 0.03, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [AppColor.accentSystem.opacity(0.32), .clear],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 0,
                endRadius: 380
            )
            .blendMode(.screen)
        }
    }
}
