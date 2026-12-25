import SwiftUI
import UIKit

struct WheelColumn: Equatable {

    static let spacing: CGFloat = 5
    static let rowHeight: CGFloat = 30
    static let font = UIFont.monospacedDigitSystemFont(ofSize: 23, weight: .regular)

    let titles: [String]
    let width: CGFloat
    var alignment: NSTextAlignment = .center
    var inset: CGFloat = 0
    var turns: Int = 1

    var rowCount: Int {
        titles.count * turns
    }

    func position(of row: Int, near start: Int? = nil) -> Int {
        guard turns > 1 else { return row }
        let count = titles.count
        let origin = start ?? rowCount / 2
        let forward = ((row - origin) % count + count) % count
        let nearest = origin + (forward > count / 2 ? forward - count : forward)
        if nearest < 0 { return nearest + count }
        return nearest < rowCount ? nearest : nearest - count
    }

    static func edge(width: CGFloat) -> WheelColumn {
        WheelColumn(titles: [""], width: width)
    }
}

@MainActor
enum Wheels {

    private static let shown = NSHashTable<WheelPickerView>.weakObjects()

    static func settle() {
        shown.allObjects.filter { $0.window != nil }.forEach { $0.onSettle?() }
    }

    fileprivate static func add(_ picker: WheelPickerView) {
        shown.add(picker)
    }
}

struct WheelPicker: UIViewRepresentable {

    static let height: CGFloat = 172
    private static let sideRoom: CGFloat = 20

    let columns: [WheelColumn]
    var touchSpan: ClosedRange<CGFloat>?
    var shift: CGFloat = 0
    var bounces: Bool = true
    @Binding var selection: [Int]
    var settle: ([Int]) -> [Int] = { $0 }

    func makeCoordinator() -> Coordinator {
        Coordinator(columns: columns, selection: $selection, settle: settle)
    }

    func makeUIView(context: Context) -> WheelPickerView {
        let picker = WheelPickerView()
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        picker.onTouch = { [weak coordinator = context.coordinator, weak picker] in
            guard let picker else { return }
            coordinator?.restOnSelection(picker)
        }
        picker.onSettle = { [weak coordinator = context.coordinator, weak picker] in
            guard let picker else { return }
            coordinator?.settleNow(picker)
        }
        picker.onScroll = { [weak coordinator = context.coordinator, weak picker] in
            guard let picker else { return }
            coordinator?.markRows(picker)
        }
        picker.shift = shift
        picker.bounces = bounces
        Wheels.add(picker)
        picker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        picker.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return picker
    }

    func updateUIView(_ picker: WheelPickerView, context: Context) {
        picker.touchSpan = touchSpan
        picker.slide(to: shift)
        let coordinator = context.coordinator
        coordinator.selection = $selection
        coordinator.settle = settle
        let hasNewColumns = coordinator.columns != columns
        if hasNewColumns {
            coordinator.columns = columns
            picker.reloadAllComponents()
        }
        guard hasNewColumns || !picker.hasMovingColumn else { return }
        coordinator.shownRows = selection
        for (component, row) in selection.enumerated() where component < columns.count {
            let column = columns[component]
            guard column.titles.indices.contains(row) else { continue }
            let isFresh = !coordinator.hasAppeared || hasNewColumns
            let standing = picker.selectedRow(inComponent: component)
            let position = column.position(of: row, near: isFresh ? nil : standing)
            guard standing != position else { continue }
            picker.selectRow(position, inComponent: component, animated: !isFresh)
            coordinator.restOnSelection(picker)
        }
        coordinator.hasAppeared = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: WheelPickerView, context: Context) -> CGSize? {
        let gaps = WheelColumn.spacing * CGFloat(columns.count - 1)
        let natural = columns.reduce(gaps) { $0 + $1.width } + Self.sideRoom
        return CGSize(width: min(proposal.width ?? natural, natural), height: proposal.height ?? Self.height)
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {

        var columns: [WheelColumn]
        var selection: Binding<[Int]>
        var settle: ([Int]) -> [Int]
        var shownRows: [Int]
        var hasAppeared = false
        private var rest: Task<Void, Never>?
        private var marking: Task<Void, Never>?

        private static let restCheck: Duration = .milliseconds(60)
        private static let rollStart: Duration = .milliseconds(400)

        init(columns: [WheelColumn], selection: Binding<[Int]>, settle: @escaping ([Int]) -> [Int]) {
            self.columns = columns
            self.selection = selection
            self.settle = settle
            shownRows = selection.wrappedValue
        }

        func numberOfComponents(in pickerView: UIPickerView) -> Int {
            columns.count
        }

        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
            columns[component].rowCount
        }

        func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat {
            WheelColumn.rowHeight
        }

        func pickerView(_ pickerView: UIPickerView, widthForComponent component: Int) -> CGFloat {
            columns[component].width
        }

        func pickerView(
            _ pickerView: UIPickerView,
            viewForRow row: Int,
            forComponent component: Int,
            reusing view: UIView?
        ) -> UIView {
            let rowView = view as? WheelRowView ?? WheelRowView()
            rowView.place = WheelRowView.Place(component: component, row: row)
            let label = rowView.label
            let column = columns[component]
            rowView.inset = column.inset
            rowView.shift = (pickerView as? WheelPickerView)?.shift ?? 0
            label.text = column.titles[row % column.titles.count]
            label.textAlignment = column.alignment
            markRowsSoon(pickerView)
            return rowView
        }

        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            var rows = shownRows
            guard rows.indices.contains(component), pickerView.selectedRow(inComponent: component) == row else { return }
            rows[component] = row % columns[component].titles.count
            shownRows = rows
            let settled = settle(rows)
            if !pickerView.hasMovingColumn {
                for (index, allowed) in settled.enumerated() where allowed != rows[index] {
                    let position = columns[index].position(of: allowed, near: pickerView.selectedRow(inComponent: index))
                    pickerView.selectRow(position, inComponent: index, animated: true)
                }
                shownRows = settled
            }
            restOnSelection(pickerView)
            guard settled != selection.wrappedValue else { return }
            selection.wrappedValue = settled
        }

        func settleNow(_ picker: WheelPickerView) {
            picker.stopColumns()
            let stands = picker.stands
            shownRows = settle(rows(at: stands))
            for (component, stand) in stands where shownRows.indices.contains(component) {
                let row = columns[component].position(of: shownRows[component], near: stand.row)
                guard row != stand.row || !stand.isAligned else { continue }
                place(picker, on: row, in: component)
            }
            restOnSelection(picker)
            storeShownRows()
        }

        func markRows(_ picker: UIPickerView) {
            let stands = picker.stands
            for rowView in picker.rowViews {
                guard let place = rowView.place, let line = line(of: place, at: stands) else { continue }
                rowView.isOffered = settle(line) == line
            }
        }

        private func markRowsSoon(_ picker: UIPickerView) {
            guard marking == nil else { return }
            marking = Task { @MainActor [weak self, weak picker] in
                guard let self else { return }
                marking = nil
                guard let picker else { return }
                markRows(picker)
            }
        }

        private func line(of place: WheelRowView.Place, at stands: [Int: WheelStand]) -> [Int]? {
            guard let distance = stands[place.component].map({ place.row - $0.row }) else { return nil }
            var line = shownRows
            for (component, column) in columns.enumerated() where column.rowCount > 1 {
                guard let stand = stands[component], line.indices.contains(component) else { return nil }
                let count = column.titles.count
                line[component] = ((stand.row + distance) % count + count) % count
            }
            return line
        }

        private func rows(at stands: [Int: WheelStand]) -> [Int] {
            var rows = shownRows
            for (component, stand) in stands where rows.indices.contains(component) {
                rows[component] = stand.row % columns[component].titles.count
            }
            return rows
        }

        private func storeShownRows() {
            guard shownRows != selection.wrappedValue else { return }
            selection.wrappedValue = shownRows
        }

        private func turnsBack(_ picker: UIPickerView) -> Bool {
            let rows = rows(at: picker.stands)
            let allowed = settle(rows)
            guard allowed != rows else { return false }
            picker.stopColumns()
            shownRows = allowed
            storeShownRows()
            return returnsToSelection(picker)
        }

        func restOnSelection(_ picker: UIPickerView) {
            rest?.cancel()
            rest = Task { @MainActor [weak self, weak picker] in
                var lastOffsets: [CGFloat] = []
                while true {
                    try? await Task.sleep(for: Self.restCheck)
                    guard !Task.isCancelled, let self, let picker, picker.window != nil else { return }
                    if self.turnsBack(picker) {
                        lastOffsets = []
                        try? await Task.sleep(for: Self.rollStart)
                        continue
                    }
                    let offsets = picker.columnOffsets
                    defer { lastOffsets = offsets }
                    guard !picker.hasMovingColumn, offsets == lastOffsets else { continue }
                    guard self.returnsToSelection(picker) else { return }
                    try? await Task.sleep(for: Self.rollStart)
                }
            }
        }

        private func returnsToSelection(_ picker: UIPickerView) -> Bool {
            shownRows = settle(shownRows)
            var isMoving = false
            for (component, stand) in picker.stands {
                let row = columns[component].position(of: shownRows[component], near: stand.row)
                if stand.row != row {
                    picker.selectRow(stand.row, inComponent: component, animated: false)
                    picker.selectRow(row, inComponent: component, animated: true)
                    isMoving = true
                } else if !stand.isAligned {
                    align(picker, to: row, in: component)
                    isMoving = true
                }
            }
            return isMoving
        }

        private func align(_ picker: UIPickerView, to row: Int, in component: Int) {
            UIView.animate(withDuration: AppMotion.Duration.wheelAlign, delay: 0, options: .allowUserInteraction) {
                self.place(picker, on: row, in: component)
            }
        }

        private func place(_ picker: UIPickerView, on row: Int, in component: Int) {
            let neighbour = row > 0 ? row - 1 : min(row + 1, columns[component].rowCount - 1)
            picker.selectRow(neighbour, inComponent: component, animated: false)
            picker.selectRow(row, inComponent: component, animated: false)
        }
    }
}

private extension UIView {

    var columnViews: [UIScrollView] {
        subviews.flatMap { ($0 as? UIScrollView).map { [$0] } ?? $0.columnViews }
    }

    var hasMovingColumn: Bool {
        columnViews.contains(where: \.isMoving)
    }

    var columnOffsets: [CGFloat] {
        columnViews.map(\.contentOffset.y)
    }

    func stopColumns() {
        for column in columnViews {
            if column.isTracking {
                column.panGestureRecognizer.isEnabled = false
                column.panGestureRecognizer.isEnabled = true
            }
            column.setContentOffset(column.contentOffset, animated: false)
        }
    }

    var rowViews: [WheelRowView] {
        subviews.flatMap { ($0 as? WheelRowView).map { [$0] } ?? $0.rowViews }
    }
}

private extension UIScrollView {

    var isMoving: Bool {
        isTracking || isDragging || isDecelerating
    }
}

private struct WheelStand {

    private static let tolerance: CGFloat = 0.5

    let row: Int
    let distance: CGFloat

    var isAligned: Bool {
        distance <= Self.tolerance
    }
}

private extension UIPickerView {

    var stands: [Int: WheelStand] {
        var nearest: [Int: WheelStand] = [:]
        for view in rowViews {
            guard let place = view.place else { continue }
            let centre = view.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), to: self)
            let distance = abs(centre.y - bounds.midY)
            if distance < nearest[place.component]?.distance ?? .infinity {
                nearest[place.component] = WheelStand(row: place.row, distance: distance)
            }
        }
        return nearest
    }
}

final class WheelPickerView: UIPickerView {

    var touchSpan: ClosedRange<CGFloat>?
    var onTouch: (() -> Void)?
    var onSettle: (() -> Void)?
    var onScroll: (() -> Void)?
    var shift: CGFloat = 0
    var bounces = true
    private var watchedColumns: [UIScrollView] = []
    private var watches: [NSKeyValueObservation] = []

    override func layoutSubviews() {
        super.layoutSubviews()
        let columns = columnViews
        columns.forEach { $0.bounces = bounces }
        guard columns != watchedColumns else { return }
        watchedColumns = columns
        watches = columns.map { column in
            column.observe(\.contentOffset) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.onScroll?() }
            }
        }
    }

    func slide(to newShift: CGFloat) {
        guard shift != newShift else { return }
        shift = newShift
        UIView.animate(withDuration: AppMotion.Duration.wheelAlign, delay: 0, options: .allowUserInteraction) {
            for row in self.rowViews {
                row.shift = newShift
                row.layoutIfNeeded()
            }
        }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if event?.type == .touches, bounds.contains(point) { onTouch?() }
        guard let touchSpan, bounds.contains(point) else { return super.hitTest(point, with: event) }
        let x = min(max(point.x - shift, bounds.midX + touchSpan.lowerBound), bounds.midX + touchSpan.upperBound)
        return super.hitTest(CGPoint(x: x, y: point.y), with: event)
    }
}

private final class WheelRowView: UIView {

    struct Place {
        let component: Int
        let row: Int
    }

    private static let refusedAlpha: CGFloat = 0.25

    let label = UILabel()
    var place: Place?

    var isOffered = true {
        didSet { alpha = isOffered ? 1 : Self.refusedAlpha }
    }

    var inset: CGFloat = 0 {
        didSet { setNeedsLayout() }
    }

    var shift: CGFloat = 0 {
        didSet { setNeedsLayout() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = WheelColumn.font
        label.textColor = .label
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.offsetBy(dx: inset + shift, dy: 0)
    }
}
