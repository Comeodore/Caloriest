import SwiftUI

private struct CollapsingLayout: Layout {

    var openness: CGFloat

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let natural = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: natural.width, height: natural.height * openness)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

extension AnyTransition {

    static var collapsingRow: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: -10)),
            removal: .opacity
        )
    }
}

extension View {

    func collapsibleHeight(collapsed: Bool) -> some View {
        CollapsingLayout(openness: collapsed ? 0 : 1) { self }
            .clipped()
            .opacity(collapsed ? 0 : 1)
            .animation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), value: collapsed)
    }

    func sectionCollapse(collapsed: Bool, duration: Double = AppMotion.Duration.rowCollapse) -> some View {
        CollapsingLayout(openness: collapsed ? 0 : 1) {
            opacity(collapsed ? 0 : 1)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.sectionContentOpacity)
                        .delay(AppMotion.Duration.sectionContentOpacityDelay),
                    value: collapsed
                )
                .offset(y: collapsed ? -4 : 0)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.sectionContentTranslate)
                        .delay(AppMotion.Duration.sectionContentTranslateDelay),
                    value: collapsed
                )
        }
        .clipped()
        .animation(AppMotion.ease(duration: duration), value: collapsed)
    }
}
