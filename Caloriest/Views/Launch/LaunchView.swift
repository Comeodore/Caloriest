import CaloriestShared
import OSLog
import SwiftUI

struct LaunchView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var spinning: Bool = false
    @State private var breathing: Bool = false
    @State private var textVisible: Bool = false

    private var motionDisabled: Bool {
        reduceMotion || UITestEnvironment.shouldDisableAnimations
    }

    var body: some View {
        ZStack {
            LaunchBackground()
                .ignoresSafeArea()

            VStack(spacing: 26) {
                ring
                textBlock
            }
            .padding(24)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Launch.view)
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[App] LaunchView.disappear") }
    }

    private var ring: some View {
        LaunchRing(size: 116)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .scaleEffect(ringScale)
            .opacity(ringOpacity)
    }

    private var ringScale: CGFloat {
        if motionDisabled { return 1.0 }
        return breathing ? 1.04 : 1.0
    }

    private var ringOpacity: Double {
        if motionDisabled { return 1.0 }
        return breathing ? 1.0 : 0.96
    }

    private var textBlock: some View {
        VStack(spacing: 8) {
            Text("Caloriest")
                .font(AppFont.launchWordmark)
                .tracking(-0.6)
                .foregroundStyle(AppColor.Onb.text)
                .accessibilityIdentifier(AccessibilityID.Launch.wordmark)

            Text("Track your day")
                .font(AppFont.launchTagline)
                .tracking(0.2)
                .foregroundStyle(AppColor.Launch.textMuted)
        }
        .opacity(textVisible ? 1.0 : 0.0)
        .offset(y: textVisible ? 0 : 8)
    }

    private func handleAppear() {
        guard !motionDisabled else {
            Self.logger.info("[App] LaunchView.appear reduceMotion/uiTest — static end state")
            spinning = false
            breathing = false
            textVisible = true
            return
        }
        Self.logger.info("[App] LaunchView.appear — spin + breathe + intro")
        withAnimation(AppMotion.Launch.spin) { spinning = true }
        withAnimation(AppMotion.Launch.breathe) { breathing = true }
        withAnimation(AppMotion.Launch.intro) { textVisible = true }
    }
}
