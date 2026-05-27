import CaloriestShared
import OSLog
import SwiftUI

struct OnbHeader: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let totalCountedSteps: Int = OnboardingStep.countedStepCount

    let step: Int
    let showsCounter: Bool
    let onBack: () -> Void
    var backDisabled: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                OnbBackChevron(onTap: handleBack, disabled: backDisabled)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.Header.backButton)

                Spacer(minLength: 0)

                if showsCounter {
                    stepCounter
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 38)

            if showsCounter {
                HStack(spacing: 4) {
                    ForEach(0..<Self.totalCountedSteps, id: \.self) { i in
                        Capsule()
                            .fill(i < step ? AppColor.Onb.accent : AppColor.Onb.tint)
                            .frame(height: 3)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .animation(AppMotion.ease(duration: 0.36), value: step)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Header.progressStrip)
            }
        }
        .padding(.top, 64)
    }

    private var stepCounter: some View {
        HStack(spacing: 0) {
            Text("STEP ")
                .foregroundStyle(AppColor.Onb.textSec)
            Text("\(step)")
                .foregroundStyle(AppColor.Onb.text)
                .fontWeight(.semibold)
            Text(" OF \(Self.totalCountedSteps)")
                .foregroundStyle(AppColor.Onb.textSec)
        }
        .font(AppFont.stepCounter)
        .tracking(1.32)
    }

    private func handleBack() {
        Self.logger.info("[Onb] Onb.header backChevron tap step=\(step, privacy: .public)")
        onBack()
    }
}
