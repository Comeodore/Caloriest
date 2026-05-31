import CaloriestShared
import OSLog
import SwiftUI

struct UndoToastOverlay: View {

    private static let logger: Logger = .caloriest(.diaryDelete)

    private static let toastHorizontalPadding: CGFloat = 16
    private static let toastVerticalPadding: CGFloat = 12
    private static let outerHorizontalPadding: CGFloat = 12

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            if let pending = coordinator.visibleToast {
                toastSurface(pending: pending)
                    .id(pending.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Calories.undoToast)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.toastIn),
            value: coordinator.visibleToast?.id
        )
    }

    private func toastSurface(pending: DiaryDeletionCoordinator.Pending) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(toastText(for: pending))
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                Self.logger
                    .info("[Diary] UndoToast.undo tap id=\(pending.entryId, privacy: .private)")
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                    coordinator.undo(entryId: pending.entryId)
                }
            } label: {
                Text("Undo")
                    .font(AppFont.bodyEmph)
                    .foregroundStyle(AppColor.textLink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete")
            .accessibilityIdentifier(AccessibilityID.Calories.undoButton)
        }
        .padding(.horizontal, Self.toastHorizontalPadding)
        .padding(.vertical, Self.toastVerticalPadding)
        .background(toastBackground)
        .padding(.horizontal, Self.outerHorizontalPadding)
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 8)
        .onAppear {
            Self.logger
                .info("[Diary] UndoToast.appear id=\(pending.entryId, privacy: .private)")
        }
    }

    private func toastText(for pending: DiaryDeletionCoordinator.Pending) -> String {
        let name = pending.foodName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            return "Removed item"
        }
        return "Removed «\(name)»"
    }

    @ViewBuilder
    private var toastBackground: some View {
        if #available(iOS 26.0, *) {
            Capsule(style: .continuous)
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: Capsule(style: .continuous))
        } else {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(AppColor.bgElevated)
                )
                .directionalBevel(
                    highlight: AppColor.borderGlass,
                    shadow: AppColor.borderGlassDark
                )
                .clipShape(Capsule(style: .continuous))
        }
    }
}
