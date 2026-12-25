import SwiftUI

struct ProgressCapsule: View {

    private static let height: CGFloat = 6

    let step: Int
    let total: Int

    private var fraction: CGFloat {
        CGFloat(step) / CGFloat(total)
    }

    var body: some View {
        Capsule()
            .fill(AppColor.Onb.tint)
            .frame(height: Self.height)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(AppColor.Onb.accent)
                        .frame(width: max(Self.height, proxy.size.width * fraction))
                }
            }
            .animation(AppMotion.standard, value: step)
    }
}
