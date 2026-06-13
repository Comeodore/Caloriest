import CaloriestShared
import OSLog
import SwiftUI

struct LaunchSplash: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    private static let ringSize: CGFloat = 130
    private static let wordmarkWidth: CGFloat = 174
    private static let wordmarkHeight: CGFloat = 71
    private static let wordmarkBottomInset: CGFloat = 96
    private static let maxRevolutions: Int = 8

    let ready: Bool
    let motionDisabled: Bool
    let logContext: String
    let onFinished: () -> Void

    @State private var angle: Double = 0
    @State private var spinning: Bool = false
    @State private var finished: Bool = false
    @State private var shouldFinish: Bool = false
    @State private var revolutions: Int = 0

    init(
        ready: Bool,
        motionDisabled: Bool,
        logContext: String = "splash",
        onFinished: @escaping () -> Void
    ) {
        self.ready = ready
        self.motionDisabled = motionDisabled
        self.logContext = logContext
        self.onFinished = onFinished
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
        .onChange(of: ready, handleReadyChange)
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
    }

    private func handleAppear() {
        guard !motionDisabled else {
            Self.logger.info("[App] LaunchSplash.appear (\(logContext, privacy: .public)) — static rest pose, no spin")
            if ready { finish() }
            return
        }
        Self.logger.info("[App] LaunchSplash.appear (\(logContext, privacy: .public)) — start revolution chain")
        if ready { shouldFinish = true }
        spinOneRevolution()
    }

    private func handleReadyChange(_ wasReady: Bool, _ isReady: Bool) {
        guard isReady else { return }
        if motionDisabled {
            Self.logger.info("[App] LaunchSplash ready (\(logContext, privacy: .public)) (static) — finishing immediately")
            finish()
        } else {
            Self.logger.info("[App] LaunchSplash ready (\(logContext, privacy: .public)) — latched to finish at next revolution boundary")
            shouldFinish = true
        }
    }

    private func spinOneRevolution() {
        guard !spinning, !finished else { return }
        spinning = true
        withAnimation(AppMotion.Launch.oneSpin) {
            angle += 360
        } completion: {
            spinning = false
            revolutions += 1
            onRevolutionComplete()
        }
    }

    private func onRevolutionComplete() {
        if shouldFinish || ready {
            Self.logger.info("[App] LaunchSplash revolution complete (\(logContext, privacy: .public)) + ready — finishing")
            finish()
        } else if revolutions >= Self.maxRevolutions {
            Self.logger.warning("[App] LaunchSplash revolution cap (\(logContext, privacy: .public)) reached — finishing without ready")
            finish()
        } else {
            spinOneRevolution()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        Self.logger.info("[App] LaunchSplash finish (\(logContext, privacy: .public))")
        onFinished()
    }
}
