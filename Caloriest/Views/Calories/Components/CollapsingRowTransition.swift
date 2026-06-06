import SwiftUI

private struct CollapsibleHeightModifier: ViewModifier {

    let collapsed: Bool
    let measuredNaturalHeight: CGFloat
    let onMeasure: (CGFloat) -> Void

    @State private var renderCollapsed: Bool

    init(collapsed: Bool, measuredNaturalHeight: CGFloat, onMeasure: @escaping (CGFloat) -> Void) {
        self.collapsed = collapsed
        self.measuredNaturalHeight = measuredNaturalHeight
        self.onMeasure = onMeasure
        _renderCollapsed = State(initialValue: collapsed)
    }

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: CollapsingRowMeasureKey.self,
                        value: proxy.size.height
                    )
                }
            )
            .onPreferenceChange(CollapsingRowMeasureKey.self) { value in
                if value > 0 { onMeasure(value) }
            }
            .frame(height: resolvedHeight, alignment: .top)
            .clipped()
            .opacity(renderCollapsed ? 0 : 1)
            .onChange(of: collapsed) { _, newValue in
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                    renderCollapsed = newValue
                }
            }
    }

    private var resolvedHeight: CGFloat? {
        guard measuredNaturalHeight > 0 else { return renderCollapsed ? 0 : nil }
        return renderCollapsed ? 0 : measuredNaturalHeight
    }
}

private struct CollapsingRowMeasureKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {

    func collapsibleHeight(
        collapsed: Bool,
        measuredNaturalHeight: CGFloat,
        onMeasure: @escaping (CGFloat) -> Void
    ) -> some View {
        modifier(
            CollapsibleHeightModifier(
                collapsed: collapsed,
                measuredNaturalHeight: measuredNaturalHeight,
                onMeasure: onMeasure
            )
        )
    }
}

private struct SectionRevealModifier: ViewModifier {

    let progress: CGFloat
    let translateOffset: CGFloat

    @State private var naturalHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: CollapsingRowHeightKey.self,
                        value: proxy.size.height
                    )
                }
            )
            .onPreferenceChange(CollapsingRowHeightKey.self) { value in
                if value > 0 { naturalHeight = value }
            }
            .frame(height: resolvedHeight, alignment: .top)
            .clipped()
            .opacity(Double(progress))
            .offset(y: translateOffset)
    }

    private var resolvedHeight: CGFloat? {
        if progress >= 0.999 { return nil }
        guard naturalHeight > 0 else { return 0 }
        return naturalHeight * progress
    }
}

private struct CollapsingRowHeightKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension AnyTransition {

    static var collapsingRow: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: -10)),
            removal: .opacity
        )
    }

    static var sectionReveal: AnyTransition {
        .modifier(
            active: SectionRevealModifier(progress: 0, translateOffset: -4),
            identity: SectionRevealModifier(progress: 1, translateOffset: 0)
        )
    }
}
