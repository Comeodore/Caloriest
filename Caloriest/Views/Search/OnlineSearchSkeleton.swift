import SwiftUI

struct OnlineSearchSkeleton: View {

    private static let rows: [(title: CGFloat, sub: CGFloat)] = [
        (150, 90),
        (120, 70),
        (170, 100),
        (130, 80)
    ]

    var body: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(Self.rows.enumerated()), id: \.offset) { index, spec in
                    row(titleWidth: spec.title, subWidth: spec.sub)
                        .hairlineBelow(index < Self.rows.count - 1)
                }
            }
        }
        .shimmering()
    }

    private func row(titleWidth: CGFloat, subWidth: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 10) {
            block(width: 48, height: 48, radius: 12)
            VStack(alignment: .leading, spacing: 6) {
                block(width: titleWidth, height: 12, radius: 4)
                block(width: subWidth, height: 10, radius: 4)
            }
            Spacer(minLength: 0)
            block(width: 40, height: 14, radius: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func block(width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(AppColor.bgTint)
            .frame(width: width, height: height)
    }
}
