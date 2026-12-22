import OSLog
import SwiftUI

struct RevealStepView: View {

    private static let logger: Logger = .caloriest(.onboarding)
    private static let retryToastDuration: Double = 2.2

    let draft: OnboardingDraftViewModel
    let uid: String
    let profileRepo: ProfileRepository
    let onFinished: () -> Void

    @Environment(AuthCoordinator.self) private var auth

    @State private var announcesFloor: Bool = false
    @State private var showsMethod: Bool = false
    @State private var startTrackingTaps: Int = 0
    @State private var isCommitting: Bool = false
    @State private var showsRetryToast: Bool = false

    private var goal: Goal? {
        draft.goal
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                OnbContent { heroBlock }

                OnbCta("Start tracking", isBusy: isCommitting, onTap: handleStartTracking)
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
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: showsRetryToast)
        .sensoryFeedback(.warning, trigger: announcesFloor) { _, announces in announces }
        .sensoryFeedback(.impact(weight: .heavy), trigger: startTrackingTaps)
        .onAppear { announcesFloor = draft.floorEngaged }
        .onChange(of: draft.floorEngaged) { _, engaged in announcesFloor = engaged }
        .onDisappear { showsRetryToast = false }
        .sheet(isPresented: $showsMethod) { PlanMethodSheet(draft: draft) }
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
                .padding(.bottom, 14)

            if draft.floorEngaged, let floorKcal = draft.floorKcal {
                Text("Raised to \(KcalFormat.plain(floorKcal)) kcal, the safe minimum for you")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.text)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 8)
            }

            methodButton

            if let goal, goal != .maintain {
                OnbPaceCard(draft: draft, showsForecast: false)
                    .padding(.top, 12)
            }

            macroLine
                .padding(.top, 22)

            Spacer(minLength: 0)
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    private var kcalHero: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(KcalFormat.plain(draft.dailyKcal ?? 0))
                .font(AppFont.revealHero)
                .tracking(-3)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(AppColor.Onb.text)
                .contentTransition(.numericText())
                .animation(
                    AppMotion.standard(duration: AppMotion.Duration.onbRise),
                    value: draft.dailyKcal
                )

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

    private func handleStartTracking() {
        guard !isCommitting else { return }
        startTrackingTaps &+= 1
        isCommitting = true

        if let goal, goal != .maintain, (draft.tdee ?? 0) <= 0 {
            Self.logger.fault(
                "[Onb] Onb.reveal.commit invariant violation: goal=\(goal.rawValue, privacy: .public) tdee<=0 → aborting commit to avoid persisting deficitPct=nil with non-maintain goal uid=\(uid, privacy: .private)"
            )
            showRetryToast()
            isCommitting = false
            return
        }

        Task {
            do {
                try await profileRepo.commitOnboarding(
                    uid: uid,
                    displayName: auth.displayName,
                    profile: PrivateProfile(from: draft),
                    currentWeightKg: draft.currentKg ?? 0,
                    today: .today()
                )
                onFinished()
            } catch {
                Self.logger.error("[Onb] Onb.reveal.commit failed: \(error.localizedDescription, privacy: .public)")
                showRetryToast()
                isCommitting = false
            }
        }
    }

    private func showRetryToast() {
        showsRetryToast = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.retryToastDuration))
            showsRetryToast = false
        }
    }
}
