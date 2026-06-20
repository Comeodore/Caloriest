import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct RecipeImportSheet: View {

    let uid: String
    let dishes: [Dish]
    let onDismiss: () -> Void

    @FirestoreQuery private var existing: [Dish]

    @State private var viewModel = RecipeImportViewModel()

    init(uid: String, dishes: [Dish], onDismiss: @escaping () -> Void) {
        self.uid = uid
        self.dishes = dishes
        self.onDismiss = onDismiss
        self._existing = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name")]
        )
    }

    var body: some View {
        RecipeImportSheetBody(
            dishes: dishes,
            existing: existing,
            uid: uid,
            viewModel: viewModel,
            onDismiss: onDismiss
        )
    }
}

struct RecipeImportLoadingSheet: View {

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Loading shared recipes…")
                .font(AppFont.rowTitle)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("recipes.import.loading")
    }
}

struct RecipeImportFailureSheet: View {

    let reason: ShareImportCoordinator.Reason
    let onRetry: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ContentUnavailableView(
                title,
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
            .accessibilityIdentifier("recipes.import.error")
            if let onRetry {
                retryButton(onRetry)
                    .padding(.horizontal, 16)
            }
            dismissButton
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var title: String {
        switch reason {
        case .notFound: "Couldn't load those recipes"
        case .expired: "This link has expired"
        case .malformed: "Couldn't read those recipes"
        }
    }

    private var message: String {
        switch reason {
        case .notFound: "Check your connection and try again."
        case .expired: "Ask the sender to share again."
        case .malformed: "The shared recipe data was incomplete or damaged."
        }
    }

    private func retryButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("Try again")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppColor.accentSystem, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipes.import.errorRetryButton")
    }

    private var dismissButton: some View {
        Button(action: onDismiss) {
            Text("Dismiss")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipes.import.errorDismissButton")
    }
}

private struct RecipeImportSheetBody: View {

    private static let logger: Logger = .caloriest(.sharing)

    let dishes: [Dish]
    let existing: [Dish]
    let uid: String
    let viewModel: RecipeImportViewModel
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            recipeList
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("recipes.import.sheet")
        .onAppear {
            Self.logger.info("[Sharing] ImportSheet.appear recipes=\(dishes.count, privacy: .public)")
        }
    }

    private var header: some View {
        Text(headerTitle)
            .font(AppFont.headline)
            .kerning(-0.43)
            .foregroundStyle(AppColor.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 14)
            .accessibilityIdentifier("recipes.import.header")
    }

    private var headerTitle: String {
        dishes.count == 1 ? "1 recipe shared with you" : "\(dishes.count) recipes shared with you"
    }

    private var recipeList: some View {
        ScrollView {
            GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(dishes.enumerated()), id: \.offset) { index, dish in
                        RecipeImportRow(dish: dish)
                            .hairlineBelow(index < dishes.count - 1)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            resultMessage
            addButton
            cancelButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var resultMessage: some View {
        if case let .done(added, total) = viewModel.state {
            Text(resultText(added: added, total: total))
                .font(AppFont.footnote)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("recipes.import.resultMessage")
        }
    }

    private func resultText(added: Int, total: Int) -> String {
        let skipped = total - added
        if skipped <= 0 {
            return added == 1 ? "Added 1 recipe" : "Added \(added) recipes"
        }
        return "Added \(added) · \(skipped) already in your library"
    }

    private var addButton: some View {
        Button(action: handleAdd) {
            Text(addButtonTitle)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppColor.accentSystem, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(addButtonDisabled)
        .opacity(addButtonDisabled ? 0.5 : 1.0)
        .accessibilityIdentifier("recipes.import.addButton")
    }

    private var addButtonTitle: String {
        switch viewModel.state {
        case .ready, .failed: "Add to my recipes"
        case .importing: "Adding…"
        case .done: "Done"
        }
    }

    private var addButtonDisabled: Bool {
        switch viewModel.state {
        case .ready: false
        case .importing, .done, .failed: true
        }
    }

    private var cancelButton: some View {
        Button(action: onDismiss) {
            Text(cancelButtonTitle)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppColor.bgTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipes.import.cancelButton")
    }

    private var cancelButtonTitle: String {
        if case .done = viewModel.state {
            return "Close"
        }
        return "Cancel"
    }

    private func handleAdd() {
        Self.logger.info("[Sharing] ImportSheet.add tap recipes=\(dishes.count, privacy: .public)")
        Task {
            await viewModel.importDishes(dishes, existing: existing, uid: uid)
            if case .done = viewModel.state {
                onDismiss()
            }
        }
    }
}

private struct RecipeImportRow: View {

    let dish: Dish

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            RecipeEmojiChip(emoji: dish.emoji, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text(dish.name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if dish.isLiquid == true {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
                Text(subline)
                    .font(AppFont.footnote.monospacedDigit())
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private var subline: String {
        let unit = MacroFormat.unitShort(isLiquid: dish.isLiquid ?? false)
        if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
            return "\(KcalFormat.plain(dish.totals.kcal)) kcal · whole portion"
        }
        return "\(KcalFormat.plain(dish.per100g.kcal)) kcal / 100 \(unit)"
    }
}
