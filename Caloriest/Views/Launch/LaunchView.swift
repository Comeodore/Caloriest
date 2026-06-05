import CaloriestShared
import OSLog
import SwiftUI

struct LaunchView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LaunchCoordinator.self) private var launch

    @State private var angle: Double = 0
    @State private var spinning: Bool = false
    @State private var breathing: Bool = false

    private static let ringSize: CGFloat = 130
    private static let wordmarkWidth: CGFloat = 174
    private static let wordmarkHeight: CGFloat = 71
    private static let wordmarkBottomInset: CGFloat = 96

    private var motionDisabled: Bool {
        reduceMotion || UITestEnvironment.shouldDisableAnimations || launch.isFirstLaunchOfBuild
    }

    var body: some View {
        ZStack {
            scenery

            ring

            VStack {
                Spacer(minLength: 0)
                Image("LaunchWordmark")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: Self.wordmarkWidth, height: Self.wordmarkHeight)
                    .padding(.bottom, Self.wordmarkBottomInset)
                    .accessibilityIdentifier(AccessibilityID.Launch.wordmark)
                    .accessibilityLabel("Caloriest")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Launch.view)
        .onAppear(perform: handleAppear)
        .onChange(of: launch.appReady, handleReadyChange)
        .onDisappear { Self.logger.info("[App] LaunchView.disappear") }
    }

    private var scenery: some View {
        Color.clear
            .overlay {
                Image("LaunchScenery")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            }
            .clipped()
            .ignoresSafeArea()
    }

    private var ring: some View {
        LaunchRing(size: Self.ringSize)
            .rotationEffect(.degrees(angle))
            .scaleEffect(ringScale)
            .opacity(ringOpacity)
    }

    private var ringScale: CGFloat {
        breathing && !launch.overlayDismissed ? 1.04 : 1.0
    }

    private var ringOpacity: Double {
        if motionDisabled { return 1.0 }
        return breathing && !launch.overlayDismissed ? 1.0 : 0.96
    }

    private func handleAppear() {
        guard !motionDisabled else {
            Self.logger.info("[App] LaunchView.appear — static rest pose, no spin")
            if launch.appReady { launch.dismissOverlay() }
            return
        }
        Self.logger.info("[App] LaunchView.appear — start revolution chain + breathe")
        withAnimation(AppMotion.Launch.breathe) { breathing = true }
        spinOneRevolution()
    }

    private func handleReadyChange(_ wasReady: Bool, _ isReady: Bool) {
        guard isReady else { return }
        if motionDisabled {
            Self.logger.info("[App] LaunchView appReady (static) — dismissing overlay immediately")
            launch.dismissOverlay()
        }
    }

    private func spinOneRevolution() {
        guard !spinning else { return }
        spinning = true
        withAnimation(AppMotion.Launch.oneSpin) {
            angle += 360
        } completion: {
            spinning = false
            onRevolutionComplete()
        }
    }

    private func onRevolutionComplete() {
        if launch.appReady {
            Self.logger.info("[App] LaunchView revolution complete + appReady — docked at storyboard pose, dismissing")
            launch.dismissOverlay()
        } else {
            spinOneRevolution()
        }
    }
}
