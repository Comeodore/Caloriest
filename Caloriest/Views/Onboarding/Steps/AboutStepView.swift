import OSLog
import SwiftUI

struct AboutStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    @State private var pickerOpen: Bool = false

    @State private var workingYear: Int = AboutStepView.defaultBirthYear()

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    private static let minYear: Int = 1940

    private var maxYear: Int {
        let currentYear = AppCalendar.shared.component(.year, from: Date())
        return currentYear - 13
    }

    private var yearRange: ClosedRange<Int> {
        Self.minYear...maxYear
    }

    private var selectedYear: Int? {
        guard let dob = draft.dateOfBirth else { return nil }
        return AppCalendar.shared.component(.year, from: dob)
    }

    private var age: Int? {
        guard let year = selectedYear else { return nil }
        return AppCalendar.shared.component(.year, from: Date()) - year
    }

    private var canContinue: Bool {
        draft.sex != nil && draft.dateOfBirth != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "A little about you",
                    sub: "Two numbers that anchor",
                    subBold: "your baseline"
                )

                sexBento
                    .padding(.top, 14)

                yearBento
                    .padding(.top, 12)

                Spacer(minLength: 0)

                OnbWhy("Sex and age tune your resting metabolic rate. Tap the year card to change it")
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("Onb.about.disappear") }
        .fullScreenCover(isPresented: $pickerOpen) {
            OnbYearWheel(
                value: $workingYear,
                range: yearRange,
                onClose: handlePickerClose,
                onDone: handlePickerDone
            )
            .presentationBackground(.clear)
        }
        .transaction { transaction in
            if pickerOpen {
                transaction.disablesAnimations = true
            }
        }
    }

    private var sexBento: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                sectionLabel("Sex")
                OnbSexSeg(
                    value: Binding(
                        get: { draft.sex },
                        set: { newValue in
                            draft.sex = newValue
                            if let newValue {
                                Self.logger.info("Onb.about.sex \(newValue.rawValue, privacy: .public)")
                            }
                        }
                    )
                )
            }
            .padding(.vertical, 4)
            .padding(.bottom, 2)
        }
    }

    private var yearBento: some View {
        Button(action: handleYearTap) {
            OnbBento {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text("Year you were born")
                            .font(.system(size: 11, weight: .medium))
                            .tracking(11 * 0.06)
                            .textCase(.uppercase)
                            .foregroundStyle(AppColor.Onb.textSec)

                        Spacer()

                        HStack(spacing: 4) {
                            Text("Tap to pick")
                                .font(.system(size: 10.5, weight: .semibold))
                                .tracking(10.5 * 0.06)
                                .textCase(.uppercase)
                            ChevronDownIcon(size: 11, color: AppColor.Onb.accent)
                        }
                        .foregroundStyle(AppColor.Onb.accent)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                    HStack(alignment: .firstTextBaseline) {
                        Text(yearDisplay)
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-1)
                            .foregroundStyle(AppColor.Onb.text)

                        Spacer()

                        HStack(spacing: 4) {
                            Text("age")
                                .foregroundStyle(AppColor.Onb.textSec)
                            Text(ageDisplay)
                                .fontWeight(.semibold)
                                .foregroundStyle(AppColor.Onb.text)
                        }
                        .font(.system(size: 13, weight: .regular))
                        .monospacedDigit()
                        .tracking(-0.08)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
                }
                .padding(.bottom, 4)
            }
        }
        .buttonStyle(.plain)
    }

    private var yearDisplay: String {
        if let year = selectedYear { return String(year) }
        return "—"
    }

    private var ageDisplay: String {
        if let age { return String(age) }
        return "—"
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .tracking(11 * 0.06)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.Onb.textSec)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
    }

    private func handleAppear() {
        Self.logger
            .info(
                "Onb.about.appear hasSex=\(draft.sex != nil, privacy: .public) hasDob=\(draft.dateOfBirth != nil, privacy: .public)"
            )
        workingYear = selectedYear ?? Self.defaultBirthYear()
    }

    private func handleYearTap() {
        workingYear = selectedYear ?? Self.defaultBirthYear()
        Self.logger.info("Onb.about.yearTap opens initial=\(workingYear, privacy: .public)")
        pickerOpen = true
    }

    private func handlePickerClose() {
        Self.logger.info("Onb.about.yearWheel.close kept=\(selectedYear ?? -1, privacy: .public)")
        pickerOpen = false
    }

    private func handlePickerDone() {
        Self.logger.info("Onb.about.yearWheel.done picked=\(workingYear, privacy: .public)")
        let components = DateComponents(year: workingYear, month: 1, day: 1)
        if let date = AppCalendar.shared.date(from: components) {
            draft.dateOfBirth = date
        }
        pickerOpen = false
    }

    private func handleContinue() {
        Self.logger
            .info(
                "Onb.about.continue tap sex=\(draft.sex?.rawValue ?? "nil", privacy: .public) year=\(selectedYear ?? -1, privacy: .public)"
            )
        onNext()
    }

    private static func defaultBirthYear() -> Int {
        let currentYear = AppCalendar.shared.component(.year, from: Date())
        return currentYear - 30
    }
}

private struct ChevronDownIcon: View {

    let size: CGFloat

    let color: Color

    var body: some View {
        ChevronDownShape()
            .stroke(
                color,
                style: StrokeStyle(
                    lineWidth: 1.8 * (size / 24.0),
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .frame(width: size, height: size)
    }
}

private struct ChevronDownShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 6 * sx, y: 9 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 15 * sy))
        path.addLine(to: CGPoint(x: 18 * sx, y: 9 * sy))
        return path
    }
}
