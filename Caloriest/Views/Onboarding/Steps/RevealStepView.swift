import OSLog
import SwiftUI

struct RevealStepView: View {

    private static let logger: Logger = .caloriest(.onboarding)

    let draft: OnboardingDraftViewModel
    let uid: String
    let profileRepo: ProfileRepository
    let onFinished: () -> Void

    @Environment(AuthCoordinator.self) private var auth
    @Environment(\.formHint) private var formHint

    @State private var announcesFloor: Bool = false
    @State private var showsMethod: Bool = false
    @State private var startTrackingTaps: Int = 0
    @State private var isCommitting: Bool = false
    @State private var revealed: Bool = false
    @State private var counted: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var goal: Goal? {
        draft.goal
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent { heroBlock }

            OnbCta("Start tracking", isBusy: isCommitting, onTap: handleStartTracking)
        }
        .sensoryFeedback(.warning, trigger: announcesFloor) { _, announces in announces }
        .sensoryFeedback(.impact(weight: .heavy), trigger: startTrackingTaps)
        .sensoryFeedback(.success, trigger: counted) { _, counted in counted && !reduceMotion }
        .task { await reveal() }
        .onAppear { announcesFloor = draft.floorEngaged }
        .onChange(of: draft.floorEngaged) { _, engaged in announcesFloor = engaged }
        .planMethodSheet(draft: draft, isPresented: $showsMethod)
    }

    private var heroBlock: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Text("Your daily target")
                .font(AppFont.title3)
                .foregroundStyle(AppColor.Onb.textSec)

            kcalHero
                .padding(.top, 18)

            methodButton

            if hasPace {
                OnbPaceCard(draft: draft, showsForecast: false)
                    .padding(.top, 24)
            }

            macroLine
                .padding(.top, 22)

            if hasPace || draft.floorEngaged {
                Text("Raised to \(Quantity.kcal(draft.floorKcal ?? 0)), the safe minimum for you")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.text)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .opacity(draft.floorEngaged ? 1 : 0)
                    .animation(AppMotion.ease, value: draft.floorEngaged)
            }

            Spacer(minLength: 0)
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private var hasPace: Bool {
        goal != nil && goal != .maintain
    }

    private var targetKcal: Double {
        Double(draft.dailyKcal ?? 0)
    }

    private var countStartKcal: Double {
        let sameDigits = pow(10, floor(log10(max(targetKcal, 1))))
        return max((targetKcal * 0.62).rounded(), sameDigits)
    }

    private var kcalHero: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            AnimatedNumber(
                value: revealed || reduceMotion ? targetKcal : countStartKcal,
                animation: counted ? AppMotion.countTweenShort : AppMotion.revealCount,
                font: AppFont.revealHero,
                color: AppColor.Onb.text,
                kerning: -3
            ) { KcalFormat.plain($0) }

            Text("kcal")
                .font(.system(size: 22, weight: .medium))
                .tracking(-0.4)
                .foregroundStyle(AppColor.Onb.textSec)
        }
    }

    private var methodButton: some View {
        Button { showsMethod = true } label: {
            Label("How is this calculated?", systemImage: "info.circle")
                .font(AppFont.footnote.weight(.semibold))
                .foregroundStyle(AppColor.Onb.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var macroLine: some View {
        let computed = MacroGrams.from(dailyKcal: Double(draft.dailyKcal ?? 0), split: draft.macroSplit)
        return HStack(spacing: 6) {
            macro("Protein", computed.protein)
            macroSeparator
            macro("Fat", computed.fat)
            macroSeparator
            macro("Carbs", computed.carbs)
        }
        .font(AppFont.footnote)
        .tracking(-0.08)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func macro(_ name: LocalizedStringKey, _ grams: Double) -> some View {
        Text(name)
            .foregroundStyle(AppColor.Onb.textSec)
            + Text(verbatim: " \(Quantity.wholeGrams(grams))")
            .fontWeight(.semibold)
            .foregroundStyle(AppColor.Onb.text)
    }

    private var macroSeparator: some View {
        Text(verbatim: "·")
            .foregroundStyle(AppColor.Onb.textTer)
    }

    private func reveal() async {
        guard !revealed else { return }
        guard !reduceMotion else {
            revealed = true
            counted = true
            return
        }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.revealLead))
        revealed = true
        try? await Task.sleep(for: .seconds(AppMotion.Duration.revealCount))
        counted = true
    }

    private func handleStartTracking() {
        guard !isCommitting else { return }
        startTrackingTaps &+= 1
        isCommitting = true

        if let goal, goal != .maintain, (draft.tdee ?? 0) <= 0 {
            Self.logger.fault(
                "[Onb] Onb.reveal.commit invariant violation: goal=\(goal.rawValue, privacy: .public) tdee<=0 → aborting commit to avoid persisting deficitPct=nil with non-maintain goal uid=\(uid, privacy: .private)"
            )
            askToRetry()
            isCommitting = false
            return
        }

        Task {
            do {
                try await profileRepo.commitOnboarding(
                    uid: uid,
                    displayName: auth.displayName,
                    profile: PrivateProfile(from: draft, displayName: auth.displayName),
                    currentWeightKg: draft.currentKg ?? 0,
                    today: .today()
                )
                onFinished()
            } catch {
                Self.logger.error("[Onb] Onb.reveal.commit failed: \(error.localizedDescription, privacy: .public)")
                askToRetry()
                isCommitting = false
            }
        }
    }

    private func askToRetry() {
        formHint.wrappedValue = .problem(String(localized: "Couldn't save. Try again."))
    }
}
