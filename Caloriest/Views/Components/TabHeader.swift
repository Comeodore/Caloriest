import SwiftUI

extension View {

    func tabHeader(
        @ViewBuilder title: () -> some View,
        @ToolbarContentBuilder actions: () -> some ToolbarContent
    ) -> some View {
        toolbar(content: actions).tabHeader(title: title)
    }

    func tabHeader(_ title: LocalizedStringKey, @ToolbarContentBuilder actions: () -> some ToolbarContent) -> some View {
        toolbar(content: actions).tabHeader(title)
    }

    func tabHeader(_ title: LocalizedStringKey) -> some View {
        tabHeader { Text(title) }
    }

    func tabHeader(@ViewBuilder title: () -> some View) -> some View {
        let title = title()
        return toolbar { TabTitle(title: title) }
            .navigationBarTitleDisplayMode(.inline)
            .background(OnbBackground().ignoresSafeArea())
            .softTopEdge()
    }

    @ViewBuilder
    func softTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

private struct TabTitle<Title: View>: ToolbarContent {

    let title: Title

    var body: some ToolbarContent {
        if #available(iOS 26.0, *) {
            item.sharedBackgroundVisibility(.hidden)
        } else {
            item
        }
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            title
                .font(AppFont.dateTitle)
                .kerning(0.36)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .hiddenUnderHint()
        }
    }
}
