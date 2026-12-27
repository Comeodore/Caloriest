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
    @Environment(\.scenePhase) private var scenePhase

    let ready: Bool
    let motionDisabled: Bool
    let coversLaunchImage: Bool
    let handsMarkOver: Bool
    let logContext: String
    let onFinished: () -> Void

    @State private var screen = UUID()
    @State private var isReady: Bool = false
    @State private var countsDown: Bool = false
    @State private var launchImageDissolved: Bool = false
    @State private var spinningSince: CFTimeInterval?
    @State private var finished: Bool = false
    @State private var turnsToSpin: Int?
    @State private var landed: Bool = false
    @State private var handedOver: Bool = false

    init(
        ready: Bool,
        motionDisabled: Bool,
        coversLaunchImage: Bool = false,
        handsMarkOver: Bool = false,
        logContext: String = "splash",
        onFinished: @escaping () -> Void
    ) {
        self.ready = ready
        self.motionDisabled = motionDisabled
        self.coversLaunchImage = coversLaunchImage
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

                LaunchMark(progress: landed ? 1 : 0, ring: launch.landing.ring)
                .transaction { $0.animation = nil } body: { $0.opacity(isMarkShown ? 1 : 0) }

                if let spinningSince {
                    LaunchSpinner(since: spinningSince, turns: turnsToSpin)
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
        .allowsHitTesting(turnsToSpin == nil && !landed && !handedOver)
        .onAppear(perform: handleAppear)
        .onDisappear {
            finished = true
            launch.launchScreenLeft(screen)
        }
        .onChange(of: scenePhase) { _, _ in countDown() }
        .onChange(of: ready) { _, _ in handOff() }
        .onChange(of: launch.landing) { _, _ in handOff() }
        .onChange(of: launchImageDissolved) { _, _ in handOff() }
        .onChange(of: spinningSince) { _, _ in handOff() }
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
        handOff()
        countDown()
    }

    private func countDown() {
        guard !countsDown, !coversLaunchImage || scenePhase == .active else { return }
        countsDown = true
        Task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.launchImageDissolve))
            launchImageDissolved = true
            spin()
            try? await Task.sleep(for: .seconds(AppMotion.Duration.launchSpin * Double(Self.maxRevolutions)))
            leaveUnready()
        }
    }

    private func handOff() {
        guard ready, !finished else { return }
        isReady = true
        switch launch.landing {
        case .awaited: break
        case .none where !handsMarkOver: finish()
        case .landing where reduceMotion: finish()
        case _ where coversLaunchImage && !launchImageDissolved: break
        case .none: finishTurn(then: handOver)
        case .landing: finishTurn(then: land)
        }
    }

    private func finishTurn(then leave: () -> Void) {
        guard let spinningSince else {
            leave()
            return
        }
        guard turnsToSpin == nil else { return }
        let turns = LaunchSpinner.turnsStarted(since: spinningSince)
        turnsToSpin = turns
        Task {
            try? await Task.sleep(for: .seconds(LaunchSpinner.timeLeft(of: turns, since: spinningSince)))
            self.spinningSince = nil
        }
    }

    private func land() {
        guard !landed else { return }
        leave(AppMotion.Launch.landing) { landed = true }
    }

    private func handOver() {
        guard !handedOver else { return }
        launch.markIsHeld = false
        leave(AppMotion.Launch.wordmarkLeave) { handedOver = true }
    }

    private func leave(_ animation: Animation, _ change: () -> Void) {
        withAnimation(animation, completionCriteria: .removed, change) {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { finish() }
        }
    }

    private func spin() {
        guard !motionDisabled, !isReady, spinningSince == nil, !finished else { return }
        spinningSince = CACurrentMediaTime()
        launch.markIsHeld = true
    }

    private func leaveUnready() {
        guard !isReady, !finished else { return }
        Self.logger.warning("[App] LaunchSplash time limit (\(logContext, privacy: .public)) reached — not ready")
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        launch.launchScreenLeft(screen)
        onFinished()
    }
}
