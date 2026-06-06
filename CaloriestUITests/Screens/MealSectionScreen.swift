import CaloriestShared
import XCTest

final class MealSectionScreen: BaseScreen {

    private let meal: Meal

    init(meal: Meal) {
        self.meal = meal
        super.init()
    }

    override var screenIdentifier: String {
        AccessibilityID.Calories.mealSectionID(for: meal)
    }

    private lazy var addButton = element(AccessibilityID.MealSection.addButton)
    private lazy var header = element(AccessibilityID.MealSection.header)

    var isDisplayed: Bool {
        wait.forHittable(rootElement)
    }

    var isRenderedInLayout: Bool {
        guard wait.forExists(rootElement, timeout: Wait.defaultTimeout) else { return false }
        let frame = rootElement.frame
        return frame.width > 0 && frame.height > 0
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

    func diaryRow(named name: String) -> XCUIElement {
        staticText(labelContaining: name)
    }

    func diaryRowIsVisible(named name: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(diaryRow(named: name), timeout: timeout)
    }

    func diaryRowIsHidden(named name: String, timeout: TimeInterval = Wait.absenceTimeout) -> Bool {
        wait.forHidden(diaryRow(named: name), timeout: timeout)
    }

    func diaryRowSubtitleIsVisible(_ subtitle: String, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        let label = app.staticTexts.element(matching: Predicate.labelEquals(subtitle).nsPredicate)
        return wait.forExists(label, timeout: timeout)
    }

    @discardableResult
    func scrollToRow(at index: Int, maxSwipes: Int = 12) -> Self {
        logger.step("Scroll down to row \(index) in \(meal.rawValue)") { _ in
            _ = self.app.swipeUpUntil(self.row(at: index), maxSwipes: maxSwipes)
        }
        return self
    }

    @discardableResult
    func scrollUpToRow(at index: Int, maxSwipes: Int = 12) -> Self {
        logger.step("Scroll up to row \(index) in \(meal.rawValue)") { _ in
            _ = self.app.swipeDownUntil(self.row(at: index), maxSwipes: maxSwipes)
        }
        return self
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

    @discardableResult
    func assertRowVisible(at index: Int) -> Self {
        logger.step("Assert row \(index) visible in \(meal.rawValue)") { _ in
            _ = self.wait.forHittable(self.row(at: index), timeout: Wait.defaultTimeout)
        }
        return self
    }

    @discardableResult
    func assertRowAbsent(at index: Int) -> Self {
        logger.step("Assert row \(index) absent in \(meal.rawValue)") { _ in
            _ = self.wait.forHidden(self.row(at: index), timeout: Wait.absenceTimeout)
        }
        return self
    }
}
