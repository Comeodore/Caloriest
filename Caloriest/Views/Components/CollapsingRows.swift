import SwiftUI

struct CollapsingRows<Item: Identifiable, Row: View>: View {

    let items: [Item]
    var hasContentBelow: Bool = false
    let isDeleted: (Item) -> Bool
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        let lastShown = items.last { !isDeleted($0) }?.id
        ForEach(items) { item in
            let collapsed = isDeleted(item)
            row(item)
                .environment(\.isRowDeleted, collapsed)
                .hairlineBelow(!collapsed && (hasContentBelow || item.id != lastShown))
                .collapsibleHeight(collapsed: collapsed)
                .transition(.collapsingRow)
        }
    }
}
