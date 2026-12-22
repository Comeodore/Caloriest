import SwiftUI

struct RecipeImportSheet: View {

    let uid: String
    let dishes: [Dish]
    let onAdded: () -> Void
    let onDismiss: () -> Void

    @State private var viewModel = RecipeImportViewModel()

    var body: some View {
        RecipeImportSheetBody(
            dishes: dishes,
            uid: uid,
            viewModel: viewModel,
            onAdded: onAdded,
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
    }
}

struct RecipeImportFailureSheet: View {

    let reason: SharedRecipeError
    let onRetry: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ContentUnavailableView(
                title,
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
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
        case .request(.offline): String(localized: "You're offline")
        case .request: String(localized: "Couldn't load the recipes")
        case .notFound: String(localized: "This link doesn't work")
        case .expired: String(localized: "This link has expired")
        case .newerVersion: String(localized: "Update Caloriest")
        case .invalidPayload, .tooLarge: String(localized: "These recipes can't be added")
        }
    }

    private var message: String {
        switch reason {
        case .request(.offline): String(localized: "Connect to the internet, then try again.")
        case let .request(failure): failure.message
        case .notFound, .expired: String(localized: "Ask the sender for a new link.")
        case .newerVersion: String(localized: "This link was made with a newer version of the app.")
        case .invalidPayload, .tooLarge: String(localized: "The link is damaged or has numbers that can't be right.")
        }
    }

    private func retryButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("Try again")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textOnAccent)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppColor.accentCta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var dismissButton: some View {
        Button(action: onDismiss) {
            Text("Dismiss")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.plain)
    }
}

private struct RecipeImportSheetBody: View {

    let dishes: [Dish]
    let uid: String
    let viewModel: RecipeImportViewModel
    let onAdded: () -> Void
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
    }

    private var headerTitle: String {
        String(localized: "\(dishes.count) recipes shared with you")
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
            if !isDone {
                cancelButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var resultMessage: some View {
        switch viewModel.state {
        case let .done(added, total) where added < total:
            footnote(resultText(added: added, total: total))
        case .failed:
            footnote(String(localized: "Couldn't add the recipes. Try again."))
        case .ready, .importing, .done:
            EmptyView()
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .kerning(-0.08)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private func resultText(added: Int, total: Int) -> String {
        if added > 0 {
            return String(localized: "The new recipes were added. You already have the others.")
        }
        return total == 1
            ? String(localized: "You already have this recipe.")
            : String(localized: "You already have these recipes.")
    }

    private var isDone: Bool {
        if case .done = viewModel.state { return true }
        return false
    }

    private var addButton: some View {
        Button(action: isDone ? onAdded : handleAdd) {
            Text(addButtonTitle)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textOnAccent)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppColor.accentCta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.state == .importing)
        .opacity(viewModel.state == .importing ? 0.5 : 1.0)
    }

    private var addButtonTitle: String {
        switch viewModel.state {
        case .ready, .failed: String(localized: "Add to my recipes")
        case .importing: String(localized: "Adding…")
        case .done: String(localized: "Done")
        }
    }

    private var cancelButton: some View {
        Button(action: onDismiss) {
            Text("Cancel")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppColor.bgTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func handleAdd() {
        Task {
            await viewModel.importDishes(dishes, uid: uid)
            if case let .done(added, total) = viewModel.state, added == total {
                onAdded()
            }
        }
    }
}

private struct RecipeImportRow: View {

    let dish: Dish

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            FoodEmojiChip.recipe(imageURL: dish.imageURL, emoji: dish.emoji)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text(dish.name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(2)
                    if dish.isLiquid == true {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
                Text(dish.summaryLine)
                    .font(AppFont.footnote.monospacedDigit())
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
