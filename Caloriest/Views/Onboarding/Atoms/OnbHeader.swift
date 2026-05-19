import OSLog
import SwiftUI

struct OnbHeader: View {

    let stepNum: Int

    let progressIdx: Int

    let onBack: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                OnbBackChevron(onTap: handleBack)

                Spacer(minLength: 0)

                stepCounter
            }
            .padding(.horizontal, 20)
            .frame(height: 38)

            HStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { i in
                    Capsule()
                        .fill(i < progressIdx ? AppColor.Onb.accent : AppColor.Onb.tint)
                        .frame(height: 3)
                        .animation(
                            AppMotion.ease(duration: 0.36),
                            value: progressIdx
                        )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .padding(.top, 10)
    }

    private func handleBack() {
        Self.logger.info("Onb.header backChevron tap stepNum=\(stepNum, privacy: .public)")
        onBack()
    }

    private var stepCounter: some View {
        HStack(spacing: 0) {
            Text("STEP ")
                .foregroundStyle(AppColor.Onb.textSec)
            Text("\(stepNum)")
                .foregroundStyle(AppColor.Onb.text)
                .fontWeight(.semibold)
            Text(" OF 6")
                .foregroundStyle(AppColor.Onb.textSec)
        }
        .font(AppFont.stepCounter)
        .tracking(1.32)
    }
}
