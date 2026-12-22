import SwiftUI

struct RecipeStepProgress: View {

    static let totalSteps = 3
    static let gapBelow: CGFloat = 18

    let step: Int

    @State private var currentSegmentFilled = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...Self.totalSteps, id: \.self) { index in
                segment(at: index)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .task {
            withAnimation(
                AppMotion.overshoot(duration: AppMotion.Duration.recipeProgressFill)
                    .delay(AppMotion.Duration.recipeProgressFillDelay)
            ) {
                currentSegmentFilled = true
            }
        }
    }

    private func segment(at index: Int) -> some View {
        Capsule()
            .fill(AppColor.bgTintStrong)
            .frame(height: 3.5)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(AppColor.accentSystem)
                        .frame(width: proxy.size.width * fillFraction(at: index))
                }
            }
            .clipShape(Capsule())
    }

    private func fillFraction(at index: Int) -> CGFloat {
        if index < step { return 1 }
        if index == step { return currentSegmentFilled ? 1 : 0 }
        return 0
    }
}
