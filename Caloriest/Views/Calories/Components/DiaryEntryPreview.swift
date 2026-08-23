import SwiftUI

struct DiaryEntryPreview: View {

    let entry: DiaryEntry
    let uid: String

    @State private var resolvedFood: Food?

    var body: some View {
        FoodPreviewCard(entry: entry, resolvedFood: resolvedFood)
            .task { await resolveFood() }
    }

    private func resolveFood() async {
        guard let foodId = entry.foodId, !foodId.isEmpty, resolvedFood == nil else { return }
        guard let food = try? await RepositoryFactory.foodRepository().fetchFood(foodIdPath: foodId, uid: uid) else {
            return
        }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade)) {
            resolvedFood = food
        }
    }
}
