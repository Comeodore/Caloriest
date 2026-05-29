import CaloriestShared
import XCTest

final class SearchScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.AddFoodSheet.Search.field
    }

    private lazy var searchField = element(AccessibilityID.AddFoodSheet.Search.field)
    private lazy var submitButton = element(AccessibilityID.AddFoodSheet.Search.submitButton)
    private lazy var clearButton = element(AccessibilityID.AddFoodSheet.Search.clearButton)
    private lazy var resultsList = element(AccessibilityID.AddFoodSheet.Search.resultsList)
    private lazy var libraryTab = element(AccessibilityID.AddFoodSheet.Search.tabLibrary)
    private lazy var recentTab = element(AccessibilityID.AddFoodSheet.Search.tabRecent)
    private lazy var favoritesTab = element(AccessibilityID.AddFoodSheet.Search.tabFavorites)
    private lazy var scanChip = element(AccessibilityID.AddFoodSheet.Search.chipScan)
    private lazy var quickChip = element(AccessibilityID.AddFoodSheet.Search.chipQuick)

    var scanChipIsHittable: Bool {
        wait.forHittable(scanChip)
    }

    var fieldIsVisible: Bool {
        wait.forVisible(searchField)
    }

    var submitButtonIsHittable: Bool {
        wait.forHittable(submitButton)
    }

    var clearButtonIsVisible: Bool {
        wait.forVisible(clearButton, timeout: Wait.shortTimeout)
    }

    var resultsListIsVisible: Bool {
        wait.forVisible(resultsList, timeout: Wait.longTimeout)
    }

    var resultsListIsHidden: Bool {
        wait.forHidden(resultsList, timeout: Wait.shortTimeout)
    }

    var libraryTabIsHittable: Bool {
        wait.forHittable(libraryTab)
    }

    var recentTabIsHittable: Bool {
        wait.forHittable(recentTab)
    }

    var favoritesTabIsHittable: Bool {
        wait.forHittable(favoritesTab)
    }

    @discardableResult
    func enterQuery(_ query: String) -> Self {
        logger.step("Enter search query '\(query)'") { _ in
            _ = searchField.tapWhenHittable()
            searchField.clearAndType(query)
        }
        return self
    }

    @discardableResult
    func tapSubmit() -> Self {
        logger.step("Tap Search submit button") { _ in
            _ = submitButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapClear() -> Self {
        logger.step("Tap clear (x) button") { _ in
            _ = clearButton.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func tapScanChip() -> ScanScreen {
        logger.step("Tap Scan action chip → Scan sub-screen") { _ in
            _ = scanChip.tapWhenHittable()
        }
        return ScanScreen(app)
    }

    @discardableResult
    func tapTab(_ tab: SearchTab) -> Self {
        logger.step("Tap Search tab '\(tab.rawValue)'") { _ in
            let tabElement = element(AccessibilityID.AddFoodSheet.Search.tabID(for: tab))
            _ = tabElement.tapWhenHittable()
        }
        return self
    }

    @discardableResult
    func assertResultRowVisible(_ name: String) -> Self {
        logger.step("Assert result row with name '\(name)' is visible") { _ in
            let row = app.staticTexts.element(
                matching: Predicate.labelContains(name).nsPredicate
            )
            _ = Wait(app).forVisible(row, timeout: Wait.longTimeout)
            XCTAssertTrue(row.exists, "Expected result row with name '\(name)' to be visible")
        }
        return self
    }

    @discardableResult
    func assertResultRowAbsent(_ name: String) -> Self {
        logger.step("Assert result row with name '\(name)' is absent") { _ in
            let row = app.staticTexts.element(
                matching: Predicate.labelContains(name).nsPredicate
            )
            _ = Wait(app).forHidden(row, timeout: Wait.shortTimeout)
            XCTAssertFalse(row.exists, "Expected result row with name '\(name)' to be absent")
        }
        return self
    }
}
