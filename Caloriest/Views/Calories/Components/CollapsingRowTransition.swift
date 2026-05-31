import SwiftUI

private struct CollapsingRowModifier: ViewModifier {

    let progress: CGFloat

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
        .modifier(
            active: CollapsingRowModifier(progress: 0),
            identity: CollapsingRowModifier(progress: 1)
        )
    }
}
