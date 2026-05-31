import CaloriestShared
import XCTest

final class MealSectionScreen: BaseScreen {

    private let meal: Meal

    init(_ app: XCUIApplication, meal: Meal) {
        self.meal = meal
        super.init(app)
    }

    override var screenIdentifier: String {
        AccessibilityID.Calories.mealSectionID(for: meal)
    }

    private lazy var addButton = element(AccessibilityID.MealSection.addButton)
    private lazy var header = element(AccessibilityID.MealSection.header)

    var isDisplayed: Bool {
        wait.forHittable(rootElement)
    }

    var addButtonIsHittable: Bool {
        wait.forHittable(addButton)
    }

    func row(at index: Int) -> XCUIElement {
        element(AccessibilityID.Calories.mealRowID(in: meal, at: index))
    }

    var firstRowIsVisible: Bool {
        wait.forHittable(row(at: 0), timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func tapHeader() -> Self {
        logger.step("Tap \(meal.rawValue) section header to toggle expand/collapse") { _ in
            _ = self.header.tapWhenHittable()
        }
        return self
    }

    private func tapDeleteButton(scopedTo scope: XCUIElement) {
        let deleteButton = scope.descendants(matching: .button)
            .matching(Predicate.labelContainsCaseInsensitive("Delete").nsPredicate)
            .firstMatch
        _ = deleteButton.tapWhenHittable(timeout: Wait.defaultTimeout)
    }

    @discardableResult
    func swipeRowToDelete(at index: Int) -> Self {
        logger.step("Swipe-to-delete row \(index) in \(meal.rawValue)") { _ in
            let target = self.row(at: index)
            _ = target.waitForExistence(timeout: Wait.defaultTimeout)
            target.swipeLeft()
            self.tapDeleteButton(scopedTo: self.app)
        }
        return self
    }

    @discardableResult
    func coordinateSwipeRowToDelete(at index: Int) -> Self {
        logger.step("Coordinate-swipe-to-delete row \(index) in \(meal.rawValue)") { _ in
            let target = self.row(at: index)
            _ = target.waitForExistence(timeout: Wait.defaultTimeout)
            let startCoord = target.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
            let endCoord = target.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))
            startCoord.press(forDuration: 0.05, thenDragTo: endCoord)
            self.tapDeleteButton(scopedTo: target)
        }
        return self
    }

    func assertRowVisible(at index: Int) -> Self {
        logger.step("Assert row \(index) visible in \(meal.rawValue)") { _ in
            _ = self.wait.forHittable(self.row(at: index), timeout: Wait.defaultTimeout)
        }
        return self
    }

    func assertRowAbsent(at index: Int) -> Self {
        logger.step("Assert row \(index) absent in \(meal.rawValue)") { _ in
            _ = self.wait.forHidden(self.row(at: index), timeout: Wait.absenceTimeout)
        }
        return self
    }
}
