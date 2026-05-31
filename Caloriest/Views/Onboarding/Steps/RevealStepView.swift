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
    }

    private static let logger: Logger = .caloriest(.onboarding)
    private static let floorToastDuration: Double = 2.2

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

    private var goal: Goal? {
        draft.goal
    }

    private var showsPaceCard: Bool {
        switch goal {
        case .lose, .gain: true
        case .maintain, .none: false
        }
    }

    private var stops: [PaceOption] {
        guard let goal, let tdee = draft.tdee, let sex = draft.sex else { return [] }
        return PaceOptions.options(for: goal, tdee: tdee, sex: sex)
    }

    private var safeIndex: Int {
        guard !stops.isEmpty else { return 0 }
        if let idx = stops.firstIndex(where: { abs($0.fraction - draft.paceFraction) < 0.0001 }) {
            return idx
        }
        return 0
    }

    private var activeStop: PaceOption? {
        guard !stops.isEmpty else { return nil }
        return stops[safeIndex]
    }

    private var displayedKcal: Int {
        draft.dailyKcal ?? 0
    }

    private var directionSign: String {
        switch goal {
        case .gain: "+"
        case .lose: "−"
        default: ""
        }
    }

    private var paceString: String {
        let kgPerWeek = draft.pacePerWeekKgDerived ?? 0
        let formatted = String(format: "%.2f", kgPerWeek)
        return formatted.hasPrefix("0.") ? String(formatted.dropFirst()) : formatted
    }

    private var paceFractionPercentString: String {
        let percent = Int((draft.paceFraction * 100.0).rounded())
        return "\(percent)%"
    }

    private var paceCardHeader: String {
        switch goal {
        case .gain: "CALORIE SURPLUS"
        case .lose: "CALORIE DEFICIT"
        case .maintain, .none: ""
        }
    }

    private var activityLabel: String {
        guard let activity = draft.activity else { return "" }
        switch activity {
        case .sedentary: return "sedentary"
        case .light: return "light"
        case .moderate: return "moderate"
        case .active: return "active"
        case .veryActive: return "very active"
        }
    }

    private var subline: AttributedString {
        var result = AttributedString()
        var bold = switch goal {
        case .lose:
            AttributedString("to lose \(paceString) kg / week")
        case .gain:
            AttributedString("to gain \(paceString) kg / week")
        case .maintain, .none:
            AttributedString("to maintain at your baseline")
        }
        bold.foregroundColor = AppColor.Onb.text
        bold.inlinePresentationIntent = .stronglyEmphasized
        result.append(bold)
        if goal != .maintain, goal != nil {
            result.append(AttributedString(" at \(activityLabel) activity"))
        }
        return result
    }

    private var formulaCopy: String {
        showsPaceCard
            ? "Mifflin–St Jeor × your activity × your pace"
            : "Mifflin–St Jeor × your activity"
    }

    private var macros: MacroGrams {
        MacroGrams.from(dailyKcal: Double(displayedKcal), split: draft.macroSplit)
    }

    private var weeks: Int {
        guard let current = draft.currentKg, let target = draft.targetKg else { return 1 }
        let delta = abs(current - target)
        guard let pace = draft.pacePerWeekKgDerived, pace > 0 else { return 1 }
        return max(1, Int((delta / pace).rounded()))
    }

    private var summaryDailyKcal: Int {
        guard let tdee = draft.tdee else { return 0 }
        return abs(displayedKcal - Int(tdee.rounded()))
    }

    private var floorKcal: Int {
        guard let sex = draft.sex, let tdee = draft.tdee else { return 0 }
        return KcalFloor.effective(for: sex, tdee: tdee)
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
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsFloorToast)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsRetryToast)
        .sensoryFeedback(.warning, trigger: showsFloorToast)
        .sensoryFeedback(.impact(weight: .heavy), trigger: startTrackingTaps)
        .onAppear(perform: handleAppear)
        .onDisappear(perform: handleDisappear)
        .onChange(of: reclampInput) { _, _ in handleReclamp(reason: "input") }
        .onChange(of: draft.paceFraction) { oldValue, newValue in
            Self.logger.info(
                "[Onb] Onb.reveal.pace.change before=\(oldValue, privacy: .public) after=\(newValue, privacy: .public) kcal=\(displayedKcal, privacy: .public) floor=\(draft.floorEngaged, privacy: .public)"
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
            activity: draft.activity
        )
    }

    private var heroBlock: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Text("YOUR DAILY TARGET")
                .font(.system(size: 11, weight: .semibold, design: .default))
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

            if showsPaceCard {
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
            Text(KcalFormat.plain(displayedKcal))
                .font(AppFont.revealHero)
                .tracking(-3)
                .foregroundStyle(AppColor.Onb.text)
                .contentTransition(.numericText())
                .animation(
                    .timingCurve(0.32, 0.72, 0, 1, duration: AppMotion.Duration.onbRise),
                    value: displayedKcal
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
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppColor.Onb.textSec)
                .frame(width: 26, height: 26)
                .background(AppColor.Onb.tintStrong, in: Circle())

            Text(formulaCopy)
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
                Text(paceCardHeader)
                    .font(.system(size: 11, weight: .medium))
                    .tracking(0.66)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.Onb.textSec)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(paceFractionPercentString)
                        .font(AppFont.paceBig)
                        .tracking(-0.5)
                        .foregroundStyle(AppColor.Onb.text)
                        .contentTransition(.numericText())

                    Text("of TDEE")
                        .font(.system(size: 13, weight: .medium))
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
                    .transition(.opacity)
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
                            .frame(width: 10, height: 10)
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
                    .transition(.opacity)
            }
        }
    }

    private var summaryRow: some View {
        HStack {
            HStack(spacing: 4) {
                Text("About")
                    .foregroundStyle(AppColor.Onb.textSec)
                Text("\(weeks) weeks")
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.Onb.text)
                Text("at this pace")
                    .foregroundStyle(AppColor.Onb.textSec)
            }

            Spacer(minLength: 0)

            HStack(spacing: 0) {
                Text("\(directionSign)\(KcalFormat.plain(summaryDailyKcal))")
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
        let proteinG = MacroFormat.grams(macros.protein)
        let fatG = MacroFormat.grams(macros.fat)
        let carbsG = MacroFormat.grams(macros.carbs)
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
        Text("Your target is at the safe minimum of \(floorKcal) kcal.")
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

    private var retryToast: some View {
        Text("Couldn't save just now. Try again.")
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
            "[Onb] Onb.reveal.appear goal=\(goal?.rawValue ?? "nil", privacy: .public) dailyKcal=\(displayedKcal, privacy: .public) floorEngaged=\(draft.floorEngaged, privacy: .public) stops=\(visibleFractions.description, privacy: .public)"
        )
        floorToastShownThisVisit = false
        reclampIfNeeded()
        maybeShowFloorToast()
    }

    private func handleDisappear() {
        Self.logger.info("[Onb] Onb.reveal.disappear")
        showsFloorToast = false
        showsRetryToast = false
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
            "[Onb] Onb.reveal.floorToast.show kcal=\(displayedKcal, privacy: .public) floor=\(floorKcal, privacy: .public)"
        )
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.floorToastDuration))
            showsFloorToast = false
            Self.logger.info("[Onb] Onb.reveal.floorToast.dismiss")
        }
    }

    private func handleStartTracking() {
        guard !isCommitting else { return }
        startTrackingTaps &+= 1
        isCommitting = true
        Self.logger.info(
            "[Onb] Onb.reveal.startTracking tap goal=\(goal?.rawValue ?? "nil", privacy: .public) dailyKcal=\(displayedKcal, privacy: .public)"
        )

        if UITestEnvironment.isRunningUITests {
            Self.logger.info("[Onb] Onb.reveal.startTracking test-mode → skip commit, call onFinished")
            isCommitting = false
            onFinished()
            return
        }

        let username = draft.username
        let displayName = auth.displayName
        if let goal, goal != .maintain, (draft.tdee ?? 0) <= 0 {
            Self.logger.fault(
                "[Onb] Onb.reveal.commit invariant violation: goal=\(goal.rawValue, privacy: .public) tdee<=0 → deficitPct/pacePerWeekKg will commit as nil uid=\(uid, privacy: .private)"
            )
        }
        let profile = PrivateProfile(from: draft)
        let currentKg = draft.currentKg ?? 0
        let today = CalendarDay.today()

        Task { @MainActor in
            do {
                try await profileRepo.commitOnboarding(
                    uid: uid,
                    username: username,
                    displayName: displayName,
                    profile: profile,
                    currentWeightKg: currentKg,
                    today: today
                )
                Self.logger.notice(
                    "[Onb] Onb.reveal.commit success uid=\(uid, privacy: .private)"
                )
                onFinished()
            } catch ProfileRepository.CommitError.usernameTaken {
                Self.logger.warning("[Onb] Onb.reveal.commit usernameTaken — bounce to Username")
                draft.usernameClaimError = true
                router.popToUsername()
            } catch {
                Self.logger.error(
                    "[Onb] Onb.reveal.commit failed: \(error.localizedDescription, privacy: .public)"
                )
                showRetryToast()
            }
            isCommitting = false
        }
    }

    private func showRetryToast() {
        retryToastTaps &+= 1
        showsRetryToast = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.floorToastDuration))
            showsRetryToast = false
        }
    }
}
