import SwiftUI

struct OnbHeader: View {

    static let barHeight: CGFloat = 44

    let step: Int
    let showsProgress: Bool
    let onBack: () -> Void
    var backDisabled: Bool = false

    var body: some View {
        HStack(spacing: 16) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(AppColor.Onb.text)
                    .frame(width: Self.barHeight, height: Self.barHeight)
                    .floatingSurface(Circle())
            }
            .buttonStyle(.scalePress)
            .disabled(backDisabled)
            .opacity(backDisabled ? 0.45 : 1)

            ProgressCapsule(step: step, total: OnboardingStep.countedStepCount)
                .opacity(showsProgress ? 1 : 0)
        }
        .overlay { HintSlot(leading: Self.barHeight, trailing: 0) }
        .padding(.horizontal, 20)
        .animation(AppMotion.standard, value: showsProgress)
    }
}
