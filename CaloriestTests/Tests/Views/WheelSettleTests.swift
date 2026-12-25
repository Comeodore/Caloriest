import SwiftUI
import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class WheelSettleTests: BaseTestCase {

    private final class Stored {
        var rows: [Int]
        var writes: Int = 0

        init(rows: [Int]) {
            self.rows = rows
        }
    }

    private final class Weight {
        var kg: Double

        init(kg: Double) {
            self.kg = kg
        }
    }

    @Observable
    final nonisolated class Target {
        var kg: Double
        var range: ClosedRange<Double>

        init(kg: Double, range: ClosedRange<Double>) {
            self.kg = kg
            self.range = range
        }
    }

    private struct TargetWheel: View {
        @Bindable var target: Target

        var body: some View {
            WeightWheel(kg: $target.kg, range: target.range)
        }
    }

    private static let losing = 30.0...89.0
    private static let gaining = 89.2...220.0
    private static let wholeKilograms = 1
    private static let tenthsOfAKilogram = 2

    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
    }

    override func tearDownWithError() throws {
        window.rootViewController = nil
        window.isHidden = true
        window = nil
        try super.tearDownWithError()
    }

    private func showPicker(
        _ column: WheelColumn,
        stored: Stored,
        settle: @escaping ([Int]) -> [Int] = { $0 }
    ) throws -> WheelPickerView {
        let selection = Binding<[Int]>(
            get: { stored.rows },
            set: { rows in
                stored.rows = rows
                stored.writes += 1
            }
        )
        return try show(WheelPicker(columns: [column], selection: selection, settle: settle))
    }

    private func show(_ wheel: some View) throws -> WheelPickerView {
        window.rootViewController = UIHostingController(rootView: wheel.frame(width: 200, height: WheelPicker.height))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        let shown = try XCTUnwrap(window.descendants(of: WheelPickerView.self).first)
        shown.layoutIfNeeded()
        return shown
    }

    private func showWeight(_ weight: Weight, range: ClosedRange<Double>? = nil) throws -> WheelPickerView {
        let kg = Binding(get: { weight.kg }, set: { weight.kg = $0 })
        return try show(range.map { WeightWheel(kg: kg, range: $0) } ?? WeightWheel(kg: kg))
    }

    private func assertThrow(
        to end: WheelPickerView.End,
        from start: Double,
        range: ClosedRange<Double>? = nil,
        stores expected: Double,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let weight = Weight(kg: start)
        let picker = try showWeight(weight, range: range)
        picker.throwAsFarAsItGoes(to: end, inComponent: Self.wholeKilograms)

        Wheels.settle()

        XCTAssertEqual(weight.kg, expected, accuracy: 0.0001, file: file, line: line)
        picker.layoutIfNeeded()
        XCTAssertEqual(picker.textInTheMiddle, Quantity.tenths(expected), file: file, line: line)
    }

    private func years() -> WheelColumn {
        WheelColumn(titles: (0..<50).map { String($0) }, width: 80)
    }

    func test_settle_storesTheRowNearestTheMiddle_once() throws {
        let stored = Stored(rows: [20])
        let picker = try showPicker(years(), stored: stored)
        picker.roll(byRows: 3.3)
        XCTAssertEqual(stored.rows, [20], "nothing is stored while the wheel is between two rows")

        Wheels.settle()
        XCTAssertEqual(stored.rows, [23])
        XCTAssertEqual(picker.selectedRow(inComponent: 0), 23)

        Wheels.settle()
        XCTAssertEqual(stored.rows, [23])
        XCTAssertEqual(stored.writes, 1)
        XCTAssertEqual(picker.selectedRow(inComponent: 0), 23)
    }

    func test_settle_aWrappingColumn_goesPastNine() throws {
        let stored = Stored(rows: [8])
        let column = WheelColumn(titles: (0...9).map { String($0) }, width: 40, turns: 20)
        let picker = try showPicker(column, stored: stored)
        picker.roll(byRows: 2.3)

        Wheels.settle()

        XCTAssertEqual(stored.rows, [0])
        XCTAssertEqual(picker.selectedRow(inComponent: 0) % 10, 0)
    }

    func test_settle_outsideTheAllowedRange_storesAndShowsTheAllowedRow() throws {
        let stored = Stored(rows: [20])
        let picker = try showPicker(years(), stored: stored) { [min($0[0], 21)] }
        picker.roll(byRows: 3.3)

        Wheels.settle()

        XCTAssertEqual(stored.rows, [21])
        XCTAssertEqual(picker.selectedRow(inComponent: 0), 21)
    }

    func test_settle_aWheelAtRest_storesNothing() throws {
        let stored = Stored(rows: [20])
        let picker = try showPicker(years(), stored: stored)

        Wheels.settle()

        XCTAssertEqual(stored.writes, 0)
        XCTAssertEqual(picker.selectedRow(inComponent: 0), 20)
    }

    func test_weightWheel_thrownPastItsEnds_storesAndShowsTheLimit() throws {
        try assertThrow(to: .last, from: 84.5, stores: 220)
        try assertThrow(to: .first, from: 84.5, stores: 30)
    }

    func test_weightWheel_tenthsTurnedPastTheHighestWeight_staysOnTheLimit() throws {
        let weight = Weight(kg: 220)
        let picker = try showWeight(weight)
        picker.roll(byRows: 3, inComponent: Self.tenthsOfAKilogram)

        Wheels.settle()

        XCTAssertEqual(weight.kg, 220, accuracy: 0.0001)
        picker.layoutIfNeeded()
        XCTAssertEqual(picker.textInTheMiddle, Quantity.tenths(220))
    }

    func test_targetWheel_losing_endsATenthBelowTheRoundedCurrentWeight() throws {
        let range = try XCTUnwrap(TargetWeight.range(goal: .lose, currentKg: 87.24))
        try assertThrow(to: .last, from: 80.5, range: range, stores: 87.1)
        try assertThrow(to: .first, from: 80.5, range: range, stores: 30)
    }

    func test_targetWheel_gaining_startsATenthAboveTheRoundedCurrentWeight() throws {
        let range = try XCTUnwrap(TargetWeight.range(goal: .gain, currentKg: 87.26))
        try assertThrow(to: .first, from: 95.5, range: range, stores: 87.4)
        try assertThrow(to: .last, from: 95.5, range: range, stores: 220)
    }

    func test_onlyWeightWheels_doNotBounce() throws {
        let weight = try showWeight(Weight(kg: 84.5)).descendants(of: UIScrollView.self)
        XCTAssertFalse(weight.isEmpty)
        XCTAssertTrue(weight.allSatisfy { !$0.bounces })

        let height = try show(HeightWheel(cm: .constant(180))).descendants(of: UIScrollView.self)
        XCTAssertFalse(height.isEmpty)
        XCTAssertTrue(height.allSatisfy(\.bounces))

        let year = try show(YearWheel(year: .constant(1990), range: 1920...2010)).descendants(of: UIScrollView.self)
        XCTAssertFalse(year.isEmpty)
        XCTAssertTrue(year.allSatisfy(\.bounces))
    }

    private func change(_ target: Target, to range: ClosedRange<Double>, on picker: WheelPickerView, shows shown: Double) async {
        target.range = range
        await pollUntil(timeout: 5) { picker.textInTheMiddle == Quantity.tenths(shown) }
    }

    func test_weightWheel_whoseRangeChanges_keepsItsWidth_showsAnAllowedValue_andStillTurns() async throws {
        let target = Target(kg: 80.5, range: Self.losing)
        let picker = try show(TargetWheel(target: target))
        let width = picker.rowSize(forComponent: Self.wholeKilograms).width
        XCTAssertGreaterThan(width, 0)

        await change(target, to: Self.gaining, on: picker, shows: 89.2)
        XCTAssertEqual(picker.rowSize(forComponent: Self.wholeKilograms).width, width, accuracy: 0.01)

        picker.roll(byRows: 5, inComponent: Self.wholeKilograms)
        Wheels.settle()
        XCTAssertEqual(target.kg, 94.2, accuracy: 0.0001)
        picker.roll(byRows: 3, inComponent: Self.tenthsOfAKilogram)
        Wheels.settle()
        XCTAssertEqual(target.kg, 94.5, accuracy: 0.0001)

        await change(target, to: Self.losing, on: picker, shows: 89.0)
        XCTAssertEqual(picker.rowSize(forComponent: Self.wholeKilograms).width, width, accuracy: 0.01)
        picker.roll(byRows: -4, inComponent: Self.wholeKilograms)
        Wheels.settle()
        XCTAssertEqual(target.kg, 85.0, accuracy: 0.0001)
    }

    func test_lateRowOfTheOldRange_storesNothing() async throws {
        let target = Target(kg: 123.1, range: Self.gaining)
        let picker = try show(TargetWheel(target: target))
        let oldRow = picker.selectedRow(inComponent: Self.wholeKilograms)
        await change(target, to: Self.losing, on: picker, shows: 89.0)
        XCTAssertNotEqual(picker.selectedRow(inComponent: Self.wholeKilograms), oldRow)

        picker.delegate?.pickerView?(picker, didSelectRow: oldRow, inComponent: Self.wholeKilograms)

        XCTAssertEqual(target.kg, 123.1, accuracy: 0.0001)
        XCTAssertEqual(picker.textInTheMiddle, Quantity.tenths(89))
    }

    func test_rowsPastTheLimit_areFaint_andAllowedOnesAreNot() async throws {
        let picker = try showWeight(Weight(kg: 89), range: Self.losing)
        let separator = WeightTenths.separator

        await pollUntil(timeout: 5) {
            picker.strengths(ofRow: "90" + separator, inComponent: Self.wholeKilograms) == [0.25]
        }
        XCTAssertEqual(picker.strengths(ofRow: "1", inComponent: Self.tenthsOfAKilogram), [0.25])
        XCTAssertEqual(picker.strengths(ofRow: "88" + separator, inComponent: Self.wholeKilograms), [1])
        XCTAssertEqual(picker.strengths(ofRow: "9", inComponent: Self.tenthsOfAKilogram), [1])
        XCTAssertEqual(picker.strengths(ofRow: "89" + separator, inComponent: Self.wholeKilograms), [1])
        XCTAssertEqual(picker.strengths(ofRow: "0", inComponent: Self.tenthsOfAKilogram), [1])
    }

    func test_wheelThrownBelowTheLimit_comesBackByItself() async throws {
        let weight = Weight(kg: 95.5)
        let range = try XCTUnwrap(TargetWeight.range(goal: .gain, currentKg: 89.1))
        let picker = try showWeight(weight, range: range)
        picker.onTouch?()
        picker.throwAsFarAsItGoes(to: .first, inComponent: Self.wholeKilograms)

        await pollUntil(timeout: 5) { picker.textInTheMiddle == Quantity.tenths(89.2) }
        XCTAssertEqual(weight.kg, 89.2, accuracy: 0.0001)
    }
}
