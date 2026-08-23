import SwiftUI

struct DiaryEntryPreview: View {

    let entry: DiaryEntry
    let uid: String
    @Binding var resolution: DiaryFoodResolver.Resolution

    var body: some View {
        FoodPreviewCard(entry: entry, resolvedFood: resolution.food)
            .task { await resolveFood() }
    }

    private func resolveFood() async {
        guard let foodId = entry.foodId, !foodId.isEmpty else { return }
        guard case let .resolved(food) = await DiaryFoodResolver.resolve(foodIdPath: foodId, uid: uid) else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade)) {
            resolution = .resolved(foodIdPath: foodId, food: food)
        }
    }
}
