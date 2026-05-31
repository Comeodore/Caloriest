import SwiftUI

private struct MeasuredHeightKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {

    func measuredHeight(_ binding: Binding<CGFloat>) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear
                    .preference(key: MeasuredHeightKey.self, value: proxy.size.height)
            }
            .onPreferenceChange(MeasuredHeightKey.self) { value in
                Task { @MainActor in
                    if value > 0, abs(binding.wrappedValue - value) > 0.5 {
                        binding.wrappedValue = value
                    }
                }
            }
        )
    }
}
