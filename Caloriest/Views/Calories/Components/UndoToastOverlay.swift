import CaloriestShared
import OSLog
import SwiftUI

struct UndoToastOverlay: View {

    private static let logger: Logger = .caloriest(.diaryDelete)

    private static let plateRadius: CGFloat = 18
    private static let outerHorizontalPadding: CGFloat = 12
    private static let trashCircleSize: CGFloat = 30

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            if let pending = coordinator.visibleToast {
                toastSurface(pending: pending)
                    .id(pending.id)
                    .transition(
                        .offset(y: 20)
                            .combined(with: .scale(scale: 0.97))
                            .combined(with: .opacity)
                    )
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Calories.undoToast)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.undoPlateIn),
            value: coordinator.visibleToast?.id
        )
    }

    private func toastSurface(pending: DiaryDeletionCoordinator.Pending) -> some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                trashCircle
                Text(toastText(for: pending))
                    .font(AppFont.subhead)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                Self.logger
                    .info("[Diary] UndoToast.undo tap id=\(pending.entryId, privacy: .private)")
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                    coordinator.undo(entryId: pending.entryId)
                }
            } label: {
                Text("Undo")
                    .font(AppFont.bodyEmph)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textLink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete")
            .accessibilityIdentifier(AccessibilityID.Calories.undoButton)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .background(toastBackground)
        .padding(.horizontal, Self.outerHorizontalPadding)
        .shadow(color: Color.black.opacity(0.16), radius: 16, x: 0, y: 12)
        .onAppear {
            Self.logger
                .info("[Diary] UndoToast.appear id=\(pending.entryId, privacy: .private)")
        }
        .onDisappear {
            Self.logger
                .info("[Diary] UndoToast.dismiss id=\(pending.entryId, privacy: .private)")
        }
    }

    private var trashCircle: some View {
        Circle()
            .fill(AppColor.destructive.opacity(0.16))
            .frame(width: Self.trashCircleSize, height: Self.trashCircleSize)
            .overlay {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColor.destructive)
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
        let shape = RoundedRectangle(cornerRadius: Self.plateRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            shape
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(AppColor.bgElevated))
                .directionalBevel(
                    highlight: AppColor.borderGlass,
                    shadow: AppColor.borderGlassDark
                )
                .clipShape(shape)
        }
    }
}
