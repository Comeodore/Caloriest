import SwiftUI

struct Presented<Value>: Identifiable {

    let id = UUID()
    let value: Value

    init(_ value: Value) {
        self.value = value
    }
}

extension View {

    func sheetAfterPrevious<Item: Identifiable>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> some View
    ) -> some View {
        modifier(SheetAfterPrevious(item: item, sheet: content))
    }
}

private struct SheetAfterPrevious<Item: Identifiable, Sheet: View>: ViewModifier {

    @Binding var item: Item?
    let sheet: (Item) -> Sheet

    @State private var shown: Item?
    @State private var onScreen: Item.ID?

    func body(content: Content) -> some View {
        content
            .sheet(item: $shown, onDismiss: finishLeaving) { shown in
                sheet(shown)
                    .id(shown.id)
                    .onAppear { onScreen = shown.id }
            }
            .onChange(of: item?.id, initial: true, follow)
    }

    private func follow() {
        if onScreen == nil {
            shown = item
        } else if item?.id != onScreen {
            shown = nil
        }
    }

    private func finishLeaving() {
        let left = onScreen
        onScreen = nil
        guard item?.id != left else {
            item = nil
            return
        }
        follow()
    }
}
