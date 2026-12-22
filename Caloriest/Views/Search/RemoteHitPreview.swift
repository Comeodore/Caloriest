import SwiftUI

struct RemoteHitPreview: View {

    let hit: FoodSearchHit
    let client: FoodSearchClientProtocol

    @State private var fetchedMacros: CachedMacros?

    var body: some View {
        FoodPreviewCard(hit: hit, macrosOverride: fetchedMacros)
            .task { await resolveMacrosIfNeeded() }
    }

    private func resolveMacrosIfNeeded() async {
        guard FoodPreviewCard.hitMacros(hit) == nil, fetchedMacros == nil else { return }
        let pick = await RemotePick.resolve(hit, client: client) { $0.per100g.complete }
        guard case let .picked(macros) = pick else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade)) {
            fetchedMacros = macros
        }
    }
}
