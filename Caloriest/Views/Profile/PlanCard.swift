import FirebaseCore
import SwiftUI

struct PlanCard: View {

    let profile: PrivateProfile?
    let weightKg: Double?
    let today: CalendarDay
    let onEdit: (PlanEditorSheet.Section) -> Void
    let onEditDailyTarget: () -> Void

    private var target: DayTarget? {
        profile?.target(weightKg: weightKg, on: today)
    }

    var body: some View {
        GlassSurface(radius: Radius.listGroupCard) {
            row("Goal", value: goal) { onEdit(.goal) }
            separator
            row("Activity", value: (profile?.activity ?? .moderate).title) { onEdit(.activity) }
            separator
            row("About you", value: aboutYou) { onEdit(.aboutYou) }
            separator
            row("Daily target", value: dailyTarget, transition: .numericText(), action: onEditDailyTarget)
                .redacted(reason: target == nil ? .placeholder : [])
        }
        .redacted(reason: profile == nil ? .placeholder : [])
        .disabled(profile == nil)
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: target == nil)
    }

    private var separator: some View {
        HairlineSeparator()
            .padding(.leading, 16)
    }

    private func row(
        _ title: LocalizedStringKey,
        value: String,
        transition: ContentTransition = .opacity,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer(minLength: 8)
                Text(value)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.textSecondary)
                    .contentTransition(transition)
                    .animation(AppMotion.ease, value: value)
                Image(systemName: "chevron.right")
                    .font(AppFont.chipLabel.weight(.semibold))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .font(AppFont.subhead)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(ListRowPressStyle())
    }

    private var goal: String {
        guard let profile else { return Goal.lose.title }
        guard profile.goal != .maintain, let targetKg = profile.targetKg else { return profile.goal.title }
        return String(localized: "\(profile.goal.title) to \(Quantity.kilograms(targetKg))")
    }

    private var aboutYou: String {
        guard let profile else { return "00 years · 000 cm" }
        let height = String(localized: "\(Quantity.number(profile.heightCm)) cm")
        let age = Age.years(bornOn: profile.dateOfBirth.dateValue(), on: today).map { String(localized: "\($0) years") }
        return [age, height].compactMap(\.self).joined(separator: " · ")
    }

    private var dailyTarget: String {
        String(localized: "\(KcalFormat.plain(target?.kcal ?? 0)) kcal")
    }
}
