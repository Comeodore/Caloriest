import SwiftUI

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
                description: Text(reason.message)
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
        case .tooManyPeople: String(localized: "This recipe can't be added")
        }
    }

    private func retryButton(_ action: @escaping () -> Void) -> some View {
        Button("Try again", action: action)
            .buttonStyle(.main)
    }

    private var dismissButton: some View {
        Button("Dismiss", action: onDismiss)
            .buttonStyle(.secondary)
    }
}

struct RecipeImportSheet: View {

    let onAdded: () -> Void
    let onDismiss: () -> Void

    @State private var viewModel: RecipeImportViewModel

    init(token: String, shared: SharedRecipes, onAdded: @escaping () -> Void, onDismiss: @escaping () -> Void) {
        self.onAdded = onAdded
        self.onDismiss = onDismiss
        _viewModel = State(initialValue: RecipeImportViewModel(token: token, shared: shared))
    }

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
        VStack(alignment: .leading, spacing: 2) {
            Text("\(viewModel.shared.offers.count) recipes shared with you")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
            if let authorName = viewModel.shared.authorName {
                Text("Created by \(authorName)")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 14)
    }

    private var recipeList: some View {
        ScrollView {
            GlassSurface(radius: Radius.card, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.shared.offers.enumerated()), id: \.offset) { index, offer in
                        RecipeImportRow(dish: offer.dish)
                            .hairlineBelow(index < viewModel.shared.offers.count - 1)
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
            if let note = viewModel.note {
                footnote(note)
            }
            addButton
            if viewModel.state != .done {
                cancelButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .kerning(-0.08)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private var addButton: some View {
        Button(addButtonTitle, action: handleAdd)
            .buttonStyle(.main)
            .disabled(viewModel.state == .importing)
    }

    private var addButtonTitle: String {
        switch viewModel.state {
        case .ready, .failed: String(localized: "Add to my recipes")
        case .importing: String(localized: "Adding…")
        case .done: String(localized: "Done")
        }
    }

    private var cancelButton: some View {
        Button("Cancel", action: onDismiss)
            .buttonStyle(.secondary)
    }

    private func handleAdd() {
        guard viewModel.state != .done else {
            onDismiss()
            return
        }
        Task {
            if await viewModel.add() { onAdded() }
        }
    }
}

private struct RecipeImportRow: View {

    let dish: Dish

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            PhotoChip(imageURL: dish.imageURL)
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
        .photoRowHeight()
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
