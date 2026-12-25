import UIKit
import XCTest
@testable import Caloriest

extension UIView {

    func descendants<Wanted: UIView>(of type: Wanted.Type) -> [Wanted] {
        subviews.flatMap { subview in
            (subview as? Wanted).map { [$0] } ?? subview.descendants(of: type)
        }
    }
}

extension WheelPickerView {

    enum End {
        case first
        case last
    }

    func roll(byRows rows: CGFloat, inComponent component: Int? = nil) {
        let columns = scrollViews(inComponent: component)
        XCTAssertFalse(columns.isEmpty)
        let targets = columns.map { $0.contentOffset.y + rows * WheelColumn.rowHeight }
        for (column, target) in zip(columns, targets) {
            column.contentOffset.y = target
        }
        layoutIfNeeded()
    }

    func throwAsFarAsItGoes(to end: End, inComponent component: Int) {
        let columns = scrollViews(inComponent: component)
        XCTAssertFalse(columns.isEmpty)
        for column in columns {
            let inset = column.adjustedContentInset
            column.contentOffset.y = end == .first
                ? -inset.top
                : column.contentSize.height + inset.bottom - column.bounds.height
        }
        layoutIfNeeded()
    }

    var textInTheMiddle: String {
        (0..<numberOfComponents).map { component in
            let labels = scrollViews(inComponent: component).flatMap { $0.descendants(of: UILabel.self) }
            let texts = labels.filter(isInTheMiddle).compactMap(\.text)
            return Set(texts).sorted().joined(separator: "|")
        }
        .joined()
    }

    func strengths(ofRow text: String, inComponent component: Int) -> Set<CGFloat> {
        let labels = scrollViews(inComponent: component).flatMap { $0.descendants(of: UILabel.self) }
        return Set(labels.filter { $0.text == text }.compactMap { $0.superview?.alpha })
    }

    private func isInTheMiddle(_ view: UIView) -> Bool {
        abs(view.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), to: self).y - bounds.midY) < 1
    }

    private func scrollViews(inComponent component: Int?) -> [UIScrollView] {
        let all = descendants(of: UIScrollView.self)
        guard let component else { return all }
        let layers = all.count / numberOfComponents
        return Array(all[component * layers..<(component + 1) * layers])
    }
}
