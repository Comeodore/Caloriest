import SwiftUI

struct UnfinishedRecipeCard: View {

    let draft: RecipeDraftSnapshot
    let onContinue: () -> Void
    let onDiscard: () -> Void

    @State private var asksToDiscard = false

    var body: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Continue your recipe?")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text(draft.name.trimmedNonEmpty ?? String(localized: "No name yet"))
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(2)
                actions
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 2)
        }
        .alert("Discard this recipe?", isPresented: $asksToDiscard) {
            Button("Keep it", role: .cancel) {}
            Button("Discard", role: .destructive, action: onDiscard)
        } message: {
            Text("What you entered will be lost.")
        }
    }

    private var actions: some View {
        HStack(spacing: 24) {
            Button("Continue", action: onContinue)
                .foregroundStyle(AppColor.accentSystem)
                .modifier(ActionLabel())
            Button("Discard") {
                asksToDiscard = true
            }
            .foregroundStyle(AppColor.textSecondary)
            .modifier(ActionLabel())
        }
        .buttonStyle(.plain)
    }

    private struct ActionLabel: ViewModifier {

        func body(content: Content) -> some View {
            content
                .font(AppFont.headline)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
    }
}
