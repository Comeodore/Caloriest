import SwiftUI

enum HistoryLength {

    static let collapsed: Int = 5
    static let expanded: Int = 60
}

struct HistoryCard<Line: Identifiable, Rows: View>: View {

    let lines: [Line]
    var isDeleted: (Line) -> Bool = { _ in false }
    @ViewBuilder let rows: (_ shown: [Line], _ hasMore: Bool) -> Rows

    @State private var expanded: Bool = false

    var body: some View {
        GlassSurface {
            rows(shown, canExpand)
            if canExpand {
                expandRow
            }
        }
    }

    private var shown: [Line] {
        let limit = expanded ? HistoryLength.expanded : HistoryLength.collapsed
        var count = 0
        return Array(lines.prefix { line in
            count += isDeleted(line) ? 0 : 1
            return count <= limit
        })
    }

    private var canExpand: Bool {
        !expanded && lines.filter { !isDeleted($0) }.count > HistoryLength.collapsed
    }

    private var expandRow: some View {
        Button {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) { expanded = true }
        } label: {
            Text("Show more")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textLink)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: ValueRow.height, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
    }
}
