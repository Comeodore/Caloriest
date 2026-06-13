import SwiftUI

private struct CollapsibleHeightModifier: ViewModifier {

    let collapsed: Bool
    let measuredNaturalHeight: CGFloat
    let onMeasure: (CGFloat) -> Void

    @State private var renderCollapsed: Bool
    @State private var isInstalled = false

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
            .onChange(of: collapsed, initial: true) { _, newValue in
                guard renderCollapsed != newValue else { return }
                if isInstalled {
                    withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                        renderCollapsed = newValue
                    }
                } else {
                    renderCollapsed = newValue
                }
            }
            .onAppear {
                if renderCollapsed != collapsed {
                    renderCollapsed = collapsed
                }
                isInstalled = true
            }
            .onDisappear {
                isInstalled = false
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

private struct SectionCollapseModifier: ViewModifier {

    let collapsed: Bool

    @State private var renderCollapsed: Bool
    @State private var animating = false
    @State private var naturalHeight: CGFloat = 0

    init(collapsed: Bool) {
        self.collapsed = collapsed
        _renderCollapsed = State(initialValue: collapsed)
    }

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: SectionCollapseHeightKey.self,
                        value: proxy.size.height
                    )
                }
            )
            .onPreferenceChange(SectionCollapseHeightKey.self) { value in
                if value > 0, !renderCollapsed, !animating { naturalHeight = value }
            }
            .opacity(renderCollapsed ? 0 : 1)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.sectionContentOpacity)
                    .delay(AppMotion.Duration.sectionContentOpacityDelay),
                value: renderCollapsed
            )
            .offset(y: renderCollapsed ? -4 : 0)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.sectionContentTranslate)
                    .delay(AppMotion.Duration.sectionContentTranslateDelay),
                value: renderCollapsed
            )
            .frame(height: resolvedHeight, alignment: .top)
            .clipped()
            .onChange(of: collapsed) { _, newValue in
                animating = true
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                    renderCollapsed = newValue
                } completion: {
                    animating = false
                }
            }
    }

    private var resolvedHeight: CGFloat? {
        if renderCollapsed { return 0 }
        if animating { return naturalHeight > 0 ? naturalHeight : nil }
        return nil
    }
}

private struct SectionCollapseHeightKey: PreferenceKey {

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
}

extension View {

    func sectionCollapse(collapsed: Bool) -> some View {
        modifier(SectionCollapseModifier(collapsed: collapsed))
    }
}
