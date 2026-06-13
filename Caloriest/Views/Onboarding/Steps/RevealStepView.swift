import CaloriestShared
import OSLog
import SwiftUI

struct RevealStepView: View {

    private struct ReclampInput: Hashable {
        let goal: Goal?
        let sex: Sex?
        let currentKg: Double?
        let heightCm: Double?
        let activity: ActivityLevel?
        let dateOfBirth: Date?
    }

    private struct CommitInputs {
        let username: String
        let displayName: String?
        let profile: PrivateProfile
        let currentKg: Double
        let today: CalendarDay
    }

    private static let logger: Logger = .caloriest(.onboarding)
    private static let floorToastDuration: Double = 2.2
    private static let commitTimeout: Duration = .seconds(10)
    private static let dotBaseSize: CGFloat = 18
    private static let dotActiveScale: CGFloat = 1.0
    private static let dotInactiveScale: CGFloat = 0.55

    let draft: OnboardingDraftViewModel
    let router: OnboardingRouter
    let uid: String
    let profileRepo: ProfileRepository
    let onFinished: () -> Void

    @Environment(AuthCoordinator.self) private var auth

    @State private var showsFloorToast: Bool = false
    @State private var floorToastShownThisVisit: Bool = false
    @State private var startTrackingTaps: Int = 0
    @State private var retryToastTaps: Int = 0
    @State private var isCommitting: Bool = false
    @State private var showsRetryToast: Bool = false
    @State private var showsOfflineToast: Bool = false

    private var goal: Goal? {
        draft.goal
    }

    private var metrics: RevealMetrics {
        RevealMetrics(draft: draft)
    }

    private var stops: [PaceOption] {
        metrics.stops
    }

    private var safeIndex: Int {
        metrics.safeIndex
    }

    private var activeStop: PaceOption? {
        metrics.activeStop
    }

    private var subline: AttributedString {
        var result = AttributedString()
        var bold = switch goal {
        case .lose:
            AttributedString("to lose \(metrics.paceString) kg / week")
        case .gain:
            AttributedString("to gain \(metrics.paceString) kg / week")
        case .maintain, .none:
            AttributedString("to maintain at your baseline")
        }
        bold.foregroundColor = AppColor.Onb.text
        bold.inlinePresentationIntent = .stronglyEmphasized
        result.append(bold)
        if goal != .maintain, goal != nil {
            result.append(AttributedString(" at \(metrics.activityLabel) activity"))
        }
        return result
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                heroBlock
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                OnbCta("Start tracking", disabled: isCommitting, onTap: handleStartTracking)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.Reveal.startButton)
            }

            if showsFloorToast {
                floorToast
                    .padding(.horizontal, 20)
                    .padding(.bottom, 90)
                    .transition(
                        .move(edge: .bottom).combined(with: .opacity)
                    )
                    .accessibilityIdentifier(AccessibilityID.Onboarding.Reveal.floorToast)
            }

            if showsRetryToast {
                retryToast
                    .padding(.horizontal, 20)
                    .padding(.bottom, 90)
                    .transition(
                        .move(edge: .bottom).combined(with: .opacity)
                    )
                    .accessibilityIdentifier("onboarding.reveal.retryToast")
            }

            if showsOfflineToast {
                offlineToast
                    .padding(.horizontal, 20)
                    .padding(.bottom, 90)
                    .transition(
                        .move(edge: .bottom).combined(with: .opacity)
                    )
                    .accessibilityIdentifier("onboarding.reveal.offlineToast")
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsFloorToast)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsRetryToast)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsOfflineToast)
        .sensoryFeedback(.warning, trigger: showsFloorToast)
        .sensoryFeedback(.impact(weight: .heavy), trigger: startTrackingTaps)
        .onAppear(perform: handleAppear)
        .onDisappear(perform: handleDisappear)
        .onChange(of: reclampInput) { _, _ in handleReclamp(reason: "input") }
        .onChange(of: draft.paceFraction) { oldValue, newValue in
            Self.logger.info(
                "[Onb] Onb.reveal.pace.change before=\(oldValue, privacy: .public) after=\(newValue, privacy: .public) kcal=\(metrics.displayedKcal, privacy: .public) floor=\(draft.floorEngaged, privacy: .public)"
            )
            maybeShowFloorToast()
        }
    }

    private var reclampInput: ReclampInput {
        ReclampInput(
            goal: draft.goal,
            sex: draft.sex,
            currentKg: draft.currentKg,
            heightCm: draft.heightCm,
            activity: draft.activity,
            dateOfBirth: draft.dateOfBirth
        )
    }

    private var heroBlock: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Text("YOUR DAILY TARGET")
                .font(AppFont.eyebrow)
                .tracking(1.10)
                .textCase(.uppercase)
                .foregroundStyle(AppColor.Onb.textSec)

            kcalHero
                .padding(.top, 18)
                .padding(.bottom, 12)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Reveal.kcalHero)

            Text(subline)
                .font(AppFont.subhead)
                .tracking(-0.24)
                .lineSpacing(15 * 0.4)
                .multilineTextAlignment(.center)
                .foregroundStyle(AppColor.Onb.textSec)
                .frame(maxWidth: 280)

            formulaChip
                .padding(.top, 22)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Reveal.formulaChip)

            if metrics.showsPaceCard {
                paceCard
                    .padding(.top, 18)
            }

            macroLine
                .padding(.top, 22)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Reveal.macroRow)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var kcalHero: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(KcalFormat.plain(metrics.displayedKcal))
                .font(AppFont.revealHero)
                .tracking(-3)
                .foregroundStyle(AppColor.Onb.text)
                .contentTransition(.numericText())
                .animation(
                    .timingCurve(0.32, 0.72, 0, 1, duration: AppMotion.Duration.onbRise),
                    value: metrics.displayedKcal
                )

            Text("kcal")
                .font(.system(size: 22, weight: .medium))
                .tracking(-0.4)
                .foregroundStyle(AppColor.Onb.textSec)
        }
    }

    private var formulaChip: some View {
        HStack(spacing: 10) {
            Text("ƒ")
                .font(AppFont.ctaBadge)
                .foregroundStyle(AppColor.Onb.textSec)
                .frame(width: 26, height: 26)
                .background(AppColor.Onb.tintStrong, in: Circle())

            Text(metrics.formulaCopy)
                .font(AppFont.footnote)
                .tracking(-0.08)
                .lineSpacing(13 * 0.4)
                .foregroundStyle(AppColor.Onb.textSec)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(AppColor.Onb.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var paceCard: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                paceHeader

                paceSlider
                    .padding(.top, 14)

                paceDotLabels
                    .padding(.top, 10)

                activeDescription
                    .padding(.top, 14)

                summaryRow
                    .padding(.top, 8)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 18)
        }
    }

    private var paceHeader: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(metrics.paceCardHeader)
                    .font(AppFont.caption2)
                    .tracking(0.66)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.Onb.textSec)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(metrics.paceFractionPercentString)
                        .font(AppFont.paceBig)
                        .tracking(-0.5)
                        .foregroundStyle(AppColor.Onb.text)
                        .contentTransition(.numericText())

                    Text("of TDEE")
                        .font(AppFont.chipLabel)
                        .foregroundStyle(AppColor.Onb.textSec)
                }
            }

            Spacer(minLength: 0)

            if let active = activeStop {
                Text(active.label)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(-0.08)
                    .foregroundStyle(AppColor.Onb.accent)
                    .lineLimit(1)
                    .padding(.bottom, 4)
                    .id(active.label)
                    .transition(.onbFadeUp(rise: 6))
                    .animation(AppMotion.standard(duration: AppMotion.Duration.onbFadeUp), value: active.label)
            }
        }
    }

    private var paceSlider: some View {
        paceSliderBody
            .accessibilityIdentifier(AccessibilityID.Onboarding.Pace.slider)
    }

    private var paceSliderBody: some View {
        GeometryReader { geo in
            let count = max(stops.count, 1)
            let dotInset: CGFloat = 9
            let usableWidth = max(geo.size.width - dotInset * 2, 0)
            let fillFraction: CGFloat = count > 1
                ? CGFloat(safeIndex) / CGFloat(count - 1)
                : 0

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColor.Onb.tint)
                    .frame(height: 3)

                Capsule()
                    .fill(AppColor.Onb.accent)
                    .frame(width: usableWidth * fillFraction, height: 3)
                    .offset(x: dotInset)

                HStack(spacing: 0) {
                    ForEach(Array(stops.enumerated()), id: \.element.fraction) { idx, stop in
                        Circle()
                            .fill(idx <= safeIndex ? AppColor.Onb.accent : AppColor.Onb.tintStrong)
                            .frame(width: Self.dotBaseSize, height: Self.dotBaseSize)
                            .scaleEffect(idx == safeIndex ? Self.dotActiveScale : Self.dotInactiveScale)
                            .animation(
                                AppMotion.ease(duration: AppMotion.Duration.onbFadeUp),
                                value: safeIndex
                            )
                            .accessibilityLabel(Text("\(Int((stop.fraction * 100).rounded())) percent, \(stop.label)"))

                        if idx < stops.count - 1 {
                            Spacer(minLength: 0)
                        }
                    }
                }
                .frame(width: geo.size.width)
                .allowsHitTesting(false)

                Circle()
                    .fill(Color.white)
                    .frame(width: 26, height: 26)
                    .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 2)
                    .offset(x: dotInset + usableWidth * fillFraction - 13)
                    .allowsHitTesting(false)
            }
            .frame(height: 30, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        snapToNearest(
                            x: value.location.x,
                            dotInset: dotInset,
                            usableWidth: usableWidth
                        )
                    }
            )
        }
        .frame(height: 30)
    }

    private func snapToNearest(x: CGFloat, dotInset: CGFloat, usableWidth: CGFloat) {
        guard !stops.isEmpty, usableWidth > 0 else { return }
        if stops.count == 1 {
            selectStop(at: 0)
            return
        }
        let clamped = min(max(x - dotInset, 0), usableWidth)
        let fraction = clamped / usableWidth
        let raw = fraction * CGFloat(stops.count - 1)
        let idx = Int(raw.rounded())
        selectStop(at: idx)
    }

    private var paceDotLabels: some View {
        HStack(spacing: 0) {
            ForEach(Array(stops.enumerated()), id: \.element.fraction) { idx, stop in
                Text("\(Int((stop.fraction * 100).rounded()))%")
                    .font(.system(size: 11, weight: idx == safeIndex ? .semibold : .regular))
                    .tracking(0.44)
                    .foregroundStyle(idx == safeIndex ? AppColor.Onb.text : AppColor.Onb.textSec)

                if idx < stops.count - 1 {
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var activeDescription: some View {
        Group {
            if let active = activeStop {
                Text(active.description)
                    .font(.system(size: 12.5))
                    .tracking(-0.08)
                    .lineSpacing(12.5 * 0.5)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(AppColor.Onb.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(AppColor.Onb.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .id(active.fraction)
                    .transition(.onbFadeUp(rise: 8))
                    .animation(AppMotion.standard(duration: AppMotion.Duration.onbFadeUpLong), value: active.fraction)
            }
        }
    }

    private var summaryRow: some View {
        HStack {
            HStack(spacing: 4) {
                Text("About")
                    .foregroundStyle(AppColor.Onb.textSec)
                Text("\(metrics.weeks) weeks")
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.Onb.text)
                Text("at this pace")
                    .foregroundStyle(AppColor.Onb.textSec)
            }

            Spacer(minLength: 0)

            HStack(spacing: 0) {
                Text("\(metrics.directionSign)\(KcalFormat.plain(metrics.summaryDailyKcal))")
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.Onb.text)
                Text(" kcal/day")
                    .foregroundStyle(AppColor.Onb.textSec)
            }
        }
        .font(.system(size: 12.5))
        .tracking(-0.08)
        .padding(.horizontal, 2)
        .padding(.top, 4)
    }

    private var macroLine: some View {
        let computed = metrics.macros
        let proteinG = MacroFormat.grams(computed.protein)
        let fatG = MacroFormat.grams(computed.fat)
        let carbsG = MacroFormat.grams(computed.carbs)
        return HStack(spacing: 6) {
            Text("Protein ")
                .foregroundStyle(AppColor.Onb.textSec)
                + Text("\(proteinG)g")
                .fontWeight(.semibold)
                .foregroundStyle(AppColor.Onb.text)
            Text("·").foregroundStyle(AppColor.Onb.textTer)
            Text("Fat ")
                .foregroundStyle(AppColor.Onb.textSec)
                + Text("\(fatG)g")
                .fontWeight(.semibold)
                .foregroundStyle(AppColor.Onb.text)
            Text("·").foregroundStyle(AppColor.Onb.textTer)
            Text("Carbs ")
                .foregroundStyle(AppColor.Onb.textSec)
                + Text("\(carbsG)g")
                .fontWeight(.semibold)
                .foregroundStyle(AppColor.Onb.text)
        }
        .font(.system(size: 13))
        .tracking(-0.08)
        .monospacedDigit()
    }

    private var floorToast: some View {
        onbToast("Your target is at the safe minimum of \(metrics.floorKcal) kcal.")
    }

    private var retryToast: some View {
        onbToast("Couldn't save just now. Try again.")
    }

    private var offlineToast: some View {
        onbToast("You appear to be offline — try again when connected.")
    }

    private func onbToast(_ text: String) -> some View {
        Text(text)
            .font(AppFont.subhead)
            .tracking(-0.24)
            .foregroundStyle(AppColor.Onb.text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(AppColor.Onb.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(AppColor.Onb.border, lineWidth: 0.5)
            )
    }

    private func selectStop(at index: Int) {
        guard stops.indices.contains(index) else { return }
        let target = stops[index].fraction
        guard abs(target - draft.paceFraction) > 0.0001 else { return }
        Self.logger.info(
            "[Onb] Onb.reveal.pace.tap index=\(index, privacy: .public) fraction=\(target, privacy: .public)"
        )
        withAnimation(AppMotion.standard(duration: 0.32)) {
            draft.paceFraction = target
        }
    }

    private func handleAppear() {
        let visibleFractions = stops.map(\.fraction)
        Self.logger.info(
            "[Onb] Onb.reveal.appear goal=\(goal?.rawValue ?? "nil", privacy: .public) dailyKcal=\(metrics.displayedKcal, privacy: .public) floorEngaged=\(draft.floorEngaged, privacy: .public) stops=\(visibleFractions.description, privacy: .public)"
        )
        floorToastShownThisVisit = false
        reclampIfNeeded()
        maybeShowFloorToast()
    }

    private func handleDisappear() {
        Self.logger.info("[Onb] Onb.reveal.disappear")
        showsFloorToast = false
        showsRetryToast = false
        showsOfflineToast = false
    }

    private func handleReclamp(reason: String) {
        let before = draft.paceFraction
        reclampIfNeeded()
        let after = draft.paceFraction
        if abs(before - after) > 0.0001 {
            Self.logger.info(
                "[Onb] Onb.reveal.reclamp reason=\(reason, privacy: .public) before=\(before, privacy: .public) after=\(after, privacy: .public)"
            )
        }
    }

    private func reclampIfNeeded() {
        guard let goal, let sex = draft.sex, let tdee = draft.tdee else { return }
        guard goal != .maintain else { return }
        draft.paceFraction = PaceOptions.clamp(
            draft.paceFraction,
            to: goal,
            tdee: tdee,
            sex: sex
        )
    }

    private func maybeShowFloorToast() {
        guard draft.floorEngaged else { return }
        guard !floorToastShownThisVisit else { return }
        floorToastShownThisVisit = true
        showsFloorToast = true
        Self.logger.info(
            "[Onb] Onb.reveal.floorToast.show kcal=\(metrics.displayedKcal, privacy: .public) floor=\(metrics.floorKcal, privacy: .public)"
        )
        scheduleToastDismiss {
            showsFloorToast = false
            Self.logger.info("[Onb] Onb.reveal.floorToast.dismiss")
        }
    }

    private func scheduleToastDismiss(_ dismiss: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.floorToastDuration))
            dismiss()
        }
    }

    private func handleStartTracking() {
        guard !isCommitting else { return }
        startTrackingTaps &+= 1
        isCommitting = true
        Self.logger.info(
            "[Onb] Onb.reveal.startTracking tap goal=\(goal?.rawValue ?? "nil", privacy: .public) dailyKcal=\(metrics.displayedKcal, privacy: .public)"
        )

        if UITestEnvironment.isRunningUITests {
            Self.logger.info("[Onb] Onb.reveal.startTracking test-mode → skip commit, call onFinished")
            isCommitting = false
            onFinished()
            return
        }

        if let goal, goal != .maintain, (draft.tdee ?? 0) <= 0 {
            Self.logger.fault(
                "[Onb] Onb.reveal.commit invariant violation: goal=\(goal.rawValue, privacy: .public) tdee<=0 → aborting commit to avoid persisting deficitPct=nil with non-maintain goal uid=\(uid, privacy: .private)"
            )
            showRetryToast()
            isCommitting = false
            return
        }

        let inputs = CommitInputs(
            username: draft.username,
            displayName: auth.displayName,
            profile: PrivateProfile(from: draft),
            currentKg: draft.currentKg ?? 0,
            today: CalendarDay.today()
        )

        Task { @MainActor in
            await runCommit(inputs)
            isCommitting = false
        }
    }

    private func runCommit(_ inputs: CommitInputs) async {
        do {
            try await commitWithTimeout(inputs)
            Self.logger.notice("[Onb] Onb.reveal.commit success uid=\(uid, privacy: .private)")
            onFinished()
        } catch ProfileRepository.CommitError.usernameTaken {
            Self.logger.warning("[Onb] Onb.reveal.commit usernameTaken — bounce to Username")
            draft.usernameClaimError = true
            router.popToUsername()
        } catch is CommitTimeout {
            await resolveAmbiguousCommit(reason: "timeout", inputs: inputs, surfaceOffline: true)
        } catch {
            Self.logger.error(
                "[Onb] Onb.reveal.commit failed: \(error.localizedDescription, privacy: .public) — resolving before retry"
            )
            await resolveAmbiguousCommit(reason: "networkFailure", inputs: inputs, surfaceOffline: false)
        }
    }

    private func resolveAmbiguousCommit(reason: String, inputs: CommitInputs, surfaceOffline: Bool) async {
        if await claimAlreadyHeldByUs(username: inputs.username) {
            Self.logger.notice(
                "[Onb] Onb.reveal.commit claim already held by us → treating as success reason=\(reason, privacy: .public) uid=\(uid, privacy: .private)"
            )
            onFinished()
            return
        }

        if surfaceOffline {
            Self.logger.warning("[Onb] Onb.reveal.commit \(reason, privacy: .public) → offline toast")
            showOfflineToast()
            return
        }

        Self.logger.info("[Onb] Onb.reveal.commit retry (\(reason, privacy: .public)) uid=\(uid, privacy: .private)")
        do {
            try await commitWithTimeout(inputs)
            Self.logger.notice("[Onb] Onb.reveal.commit retry success uid=\(uid, privacy: .private)")
            onFinished()
        } catch ProfileRepository.CommitError.usernameTaken {
            if await claimAlreadyHeldByUs(username: inputs.username) {
                Self.logger.notice("[Onb] Onb.reveal.commit retry usernameTaken but held by us → success")
                onFinished()
                return
            }
            Self.logger.warning("[Onb] Onb.reveal.commit retry usernameTaken — bounce to Username")
            draft.usernameClaimError = true
            router.popToUsername()
        } catch is CommitTimeout {
            Self.logger.error("[Onb] Onb.reveal.commit retry timed out → offline toast")
            showOfflineToast()
        } catch {
            Self.logger.error(
                "[Onb] Onb.reveal.commit retry failed: \(error.localizedDescription, privacy: .public) → retry toast"
            )
            showRetryToast()
        }
    }

    private func claimAlreadyHeldByUs(username: String) async -> Bool {
        do {
            let claimUid = try await profileRepo.usernameClaimUid(username: username)
            return claimUid == uid
        } catch {
            Self.logger.error(
                "[Onb] Onb.reveal.commit claim re-read failed: \(error.localizedDescription, privacy: .public)"
            )
            return false
        }
    }

    private func commitWithTimeout(_ inputs: CommitInputs) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await profileRepo.commitOnboarding(
                    uid: uid,
                    username: inputs.username,
                    displayName: inputs.displayName,
                    profile: inputs.profile,
                    currentWeightKg: inputs.currentKg,
                    today: inputs.today
                )
            }
            group.addTask {
                try await Task.sleep(for: Self.commitTimeout)
                throw CommitTimeout()
            }
            defer { group.cancelAll() }
            try await group.next()
        }
    }

    private func showRetryToast() {
        retryToastTaps &+= 1
        showsRetryToast = true
        scheduleToastDismiss { showsRetryToast = false }
    }

    private func showOfflineToast() {
        showsOfflineToast = true
        scheduleToastDismiss { showsOfflineToast = false }
    }
}

private struct CommitTimeout: Error {}
