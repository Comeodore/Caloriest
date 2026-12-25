import OSLog
import SwiftUI

struct LaunchSplash: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    private static let wordmarkWidth: CGFloat = 174
    private static let wordmarkHeight: CGFloat = 71
    private static let wordmarkBottomInset: CGFloat = 96
    private static let maxRevolutions: Int = 8

    @Environment(LaunchCoordinator.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let ready: Bool
    let motionDisabled: Bool
    let handsMarkOver: Bool
    let logContext: String
    let onFinished: () -> Void

    @State private var screen = UUID()
    @State private var isReady: Bool = false
    @State private var spinningSince: CFTimeInterval?
    @State private var turn: Double = 0
    @State private var finished: Bool = false
    @State private var finishingTurn: Bool = false
    @State private var turnFinished: Bool = false
    @State private var landed: Bool = false
    @State private var handedOver: Bool = false

    init(
        ready: Bool,
        motionDisabled: Bool,
        handsMarkOver: Bool = false,
        logContext: String = "splash",
        onFinished: @escaping () -> Void
    ) {
        self.ready = ready
        self.motionDisabled = motionDisabled
        self.handsMarkOver = handsMarkOver
        self.logContext = logContext
        self.onFinished = onFinished
    }

    var body: some View {
        ZStack {
            ZStack {
                scenery
                    .opacity(landed ? 0 : 1)
                    .animation(AppMotion.Launch.sceneryFade, value: landed)

                LaunchMark(
                    turn: turn,
                    turnFinish: finishingTurn ? 1 : 0,
                    progress: landed ? 1 : 0,
                    ring: launch.landing.ring
                )
                .transaction { $0.animation = nil } body: { $0.opacity(isMarkShown ? 1 : 0) }

                if let spinningSince {
                    LaunchSpinner(since: spinningSince)
                        .frame(width: LaunchRingGeometry.mark.size, height: LaunchRingGeometry.mark.size)
                        .transition(.identity)
                }
            }
            .compositingGroup()
            .opacity(handedOver ? 0 : 1)
            .animation(AppMotion.Launch.overlayFade, value: handedOver)

            wordmark
                .opacity(landed || handedOver ? 0 : 1)
                .animation(AppMotion.Launch.overlayFade, value: landed)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(!finishingTurn && !landed && !handedOver)
        .onAppear(perform: handleAppear)
        .onDisappear {
            finished = true
            launch.launchScreenLeft(screen)
        }
        .onChange(of: ready) { _, _ in handOff() }
        .onChange(of: launch.landing) { _, _ in handOff() }
    }

    private var isMarkShown: Bool {
        spinningSince == nil && !(landed && launch.landing.ring == nil)
    }

    private var wordmark: some View {
        VStack {
            Spacer(minLength: 0)
            Image("LaunchWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: Self.wordmarkWidth, height: Self.wordmarkHeight)
                .padding(.bottom, Self.wordmarkBottomInset)
        }
    }

    private var scenery: some View {
        Color.clear
            .overlay {
                Image("LaunchScenery")
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .ignoresSafeArea()
    }

    private func handleAppear() {
        launch.openForLanding(on: screen)
        guard !ready else {
            handOff()
            return
        }
        guard !motionDisabled else { return }
        Task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.launchSpinLead))
            await spin()
        }
    }

    private func handOff() {
        guard ready, !finished else { return }
        isReady = true
        switch launch.landing {
        case .awaited: break
        case .none where handsMarkOver: finishTurn(then: handOver)
        case .none: finish()
        case .landing where reduceMotion: finish()
        case .landing: land()
        }
    }

    private func finishTurn(then leave: () -> Void) {
        guard spinningSince != nil || finishingTurn, !turnFinished else {
            leave()
            return
        }
        guard !finishingTurn else { return }
        stopSpinning()
        withAnimation(AppMotion.Launch.finishTurn, completionCriteria: .removed) {
            finishingTurn = true
        } completion: {
            turnFinished = true
            launch.markIsTurning = false
            handOff()
        }
    }

    private func land() {
        guard !landed else { return }
        stopSpinning()
        leave(AppMotion.Launch.landing) { landed = true }
    }

    private func handOver() {
        guard !handedOver else { return }
        leave(AppMotion.Launch.wordmarkLeave) { handedOver = true }
    }

    private func leave(_ animation: Animation, _ change: () -> Void) {
        withAnimation(animation, completionCriteria: .removed, change) {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { finish() }
        }
    }

    private func spin() async {
        guard !isReady, spinningSince == nil, !finished else { return }
        spinningSince = CACurrentMediaTime()
        launch.markIsTurning = true
        try? await Task.sleep(for: .seconds(AppMotion.Duration.launchSpin * Double(Self.maxRevolutions)))
        guard !isReady, !finished else { return }
        Self.logger.warning("[App] LaunchSplash revolution cap (\(logContext, privacy: .public)) reached — not ready")
        finish()
    }

    private func stopSpinning() {
        guard let since = spinningSince else { return }
        turn = LaunchSpinner.turn(since: since)
        spinningSince = nil
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        launch.launchScreenLeft(screen)
        onFinished()
    }
}
