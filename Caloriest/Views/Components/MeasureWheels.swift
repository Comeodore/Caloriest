import SwiftUI

struct YearWheel: View {

    @Binding var year: Int
    let range: ClosedRange<Int>

    var body: some View {
        WheelPicker(
            columns: [WheelColumn(titles: range.map { String($0) }, width: WheelNumber.width)],
            selection: Binding(
                get: { [min(max(year, range.lowerBound), range.upperBound) - range.lowerBound] },
                set: { year = range.lowerBound + ($0.first ?? 0) }
            )
        )
    }
}

struct HeightWheel: View {

    @Binding var cm: Double

    private static let range = Int(HeightLimits.minCm)...Int(HeightLimits.maxCm)

    var body: some View {
        WheelPicker(
            columns: [WheelColumn(titles: Self.range.map { String($0) }, width: WheelNumber.width)],
            selection: Binding(
                get: { [min(max(Int(cm.rounded()), Self.range.lowerBound), Self.range.upperBound) - Self.range.lowerBound] },
                set: { cm = Double(Self.range.lowerBound + ($0.first ?? 0)) }
            )
        )
    }
}

struct WeightWheel: View {

    @Binding var kg: Double
    var range: ClosedRange<Double> = WeightLimits.range

    private static let tenthTitles = (0...9).map { String($0) }
    private static let rowsPastTheEnd = 4

    private var tenths: ClosedRange<Int> {
        WeightTenths.of(range.lowerBound)...max(WeightTenths.of(range.lowerBound), WeightTenths.of(range.upperBound))
    }

    private var wholes: ClosedRange<Int> {
        (tenths.lowerBound / 10 - Self.rowsPastTheEnd)...(tenths.upperBound / 10 + Self.rowsPastTheEnd)
    }

    private var shownWeight: Int {
        min(max(WeightTenths.of(kg), tenths.lowerBound), tenths.upperBound)
    }

    private func rows(of weight: Int) -> [Int] {
        let allowed = min(max(weight, tenths.lowerBound), tenths.upperBound)
        return [0, allowed / 10 - wholes.lowerBound, allowed % 10, 0]
    }

    private func weight(of rows: [Int]) -> Int {
        (wholes.lowerBound + rows[1]) * 10 + rows[2]
    }

    var body: some View {
        let number = WheelNumber()
        WheelPicker(
            columns: number.columns(wholes: wholes.map { String($0) }, tenths: Self.tenthTitles),
            touchSpan: number.touchSpan,
            shift: number.shift(of: String(shownWeight / 10)),
            bounces: false,
            selection: Binding(
                get: { rows(of: shownWeight) },
                set: { kg = Double(weight(of: $0)) / 10 }
            ),
            settle: { rows(of: weight(of: $0)) }
        )
    }
}

private struct WheelNumber {

    static let width: CGFloat = 126
    private static let tenthTurns = 100

    private let wholeWidth: CGFloat
    private let separatorWidth: CGFloat
    private let digitWidth: CGFloat

    init() {
        let widest = String(Int(WeightLimits.maxKg))
        wholeWidth = WheelColumn.font.width(of: widest + WeightTenths.separator)
        separatorWidth = WheelColumn.font.width(of: WeightTenths.separator)
        digitWidth = WheelColumn.font.width(of: "0")
    }

    private var wholeEnd: CGFloat {
        (wholeWidth - digitWidth) / 2 - separatorWidth
    }

    var touchSpan: ClosedRange<CGFloat> {
        (wholeEnd - 1)...(wholeEnd + WheelColumn.spacing + 1)
    }

    func shift(of whole: String) -> CGFloat {
        (WheelColumn.font.width(of: whole + WeightTenths.separator) - wholeWidth) / 2
    }

    func columns(wholes: [String], tenths: [String]) -> [WheelColumn] {
        let gap = WheelColumn.spacing
        let tenthWidth = digitWidth + 2 * (separatorWidth - gap)
        let before = Self.width / 2 + wholeEnd - gap - wholeWidth
        let after = Self.width / 2 - wholeEnd - gap - tenthWidth - gap
        return [
            .edge(width: before),
            WheelColumn(
                titles: wholes.map { $0 + WeightTenths.separator },
                width: wholeWidth,
                alignment: .right,
                inset: separatorWidth
            ),
            WheelColumn(titles: tenths, width: tenthWidth, turns: Self.tenthTurns),
            .edge(width: after)
        ]
    }
}
