import CaloriestShared
import XCTest

final class SearchScreen: BaseScreen {

    override var screenIdentifier: String {
        AccessibilityID.AddFoodSheet.Search.field
    }

    private lazy var searchField = element(AccessibilityID.AddFoodSheet.Search.field)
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
        wait.forHittable(searchField)
    }

    var clearButtonIsVisible: Bool {
        wait.forExists(clearButton, timeout: Wait.shortTimeout)
    }

    var resultsListIsVisible: Bool {
        wait.forExists(resultsList, timeout: Wait.longTimeout)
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
    func submitViaKeyboard() -> Self {
        logger.step("Submit search via keyboard Return key") { _ in
            searchField.typeText("\n")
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
        return ScanScreen()
    }

    var quickChipIsHittable: Bool {
        wait.forHittable(quickChip)
    }

    @discardableResult
    func tapQuickChip() -> QuickAddScreen {
        logger.step("Tap Quick action chip → Quick Add sub-screen") { _ in
            _ = quickChip.tapWhenHittable()
        }
        return QuickAddScreen()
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
            let row = self.app.staticTexts.element(
                matching: Predicate.labelContains(name).nsPredicate
            )
            _ = self.wait.forExists(row, timeout: Wait.longTimeout)
            XCTAssertTrue(row.exists, "Expected result row with name '\(name)' to be visible")
        }
        return self
    }

    @discardableResult
    func tapResultRow(_ name: String) -> PortionScreen {
        logger.step("Tap search result row '\(name)' → portion picker") { _ in
            _ = self.wait.forExists(self.resultsList, timeout: Wait.longTimeout)
            let row = self.app.staticTexts.element(
                matching: Predicate.labelContains(name).nsPredicate
            )
            _ = row.tapWhenHittable()
        }
        return PortionScreen()
    }

    @discardableResult
    func assertResultRowAbsent(_ name: String) -> Self {
        logger.step("Assert result row with name '\(name)' is absent") { _ in
            let row = self.app.staticTexts.element(
                matching: Predicate.labelContains(name).nsPredicate
            )
            _ = self.wait.forHidden(row, timeout: Wait.shortTimeout)
            XCTAssertFalse(row.exists, "Expected result row with name '\(name)' to be absent")
        }
        return self
    }

    @discardableResult
    func assertResultSubtitleVisible(_ subtitle: String) -> Self {
        logger.step("Assert a result subtitle text equals '\(subtitle)'") { _ in
            let label = self.app.staticTexts.element(
                matching: Predicate.labelEquals(subtitle).nsPredicate
            )
            _ = self.wait.forExists(label, timeout: Wait.longTimeout)
            XCTAssertTrue(label.exists, "Expected a result subtitle '\(subtitle)' to be visible")
        }
        return self
    }

    func libraryRow(at index: Int) -> XCUIElement {
        element(AccessibilityID.AddFoodSheet.Search.libraryRowID(at: index))
    }

    func libraryRowIsVisible(at index: Int, timeout: TimeInterval = Wait.defaultTimeout) -> Bool {
        wait.forExists(libraryRow(at: index), timeout: timeout)
    }

    @discardableResult
    func assertLibraryRowVisible(at index: Int) -> Self {
        logger.step("Assert library row \(index) is visible") { _ in
            _ = self.wait.forExists(self.libraryRow(at: index), timeout: Wait.defaultTimeout)
        }
        return self
    }

    private lazy var aiLoadingContainer = element(AccessibilityID.AddFoodSheet.Search.aiLoading)
    private lazy var aiResultCard = element(AccessibilityID.AddFoodSheet.Search.aiResultCard)
    private lazy var aiMessage = element(AccessibilityID.AddFoodSheet.Search.aiMessage)

    var aiLoadingContainerIsVisible: Bool {
        wait.forExists(aiLoadingContainer, timeout: Wait.defaultTimeout)
    }

    var aiResultCardIsVisible: Bool {
        wait.forExists(aiResultCard, timeout: Wait.longTimeout)
    }

    var aiMessageIsVisible: Bool {
        wait.forExists(aiMessage, timeout: Wait.longTimeout)
    }

    var aiResultCardIsAbsent: Bool {
        wait.forHidden(aiResultCard, timeout: Wait.shortTimeout)
    }

    @discardableResult
    func assertAIResultCardVisible() -> Self {
        logger.step("Assert AI result card is visible") { _ in
            _ = self.wait.forExists(self.aiResultCard, timeout: Wait.longTimeout)
            XCTAssertTrue(self.aiResultCard.exists, "AI result card must be visible after a successful AI lookup")
        }
        return self
    }

    @discardableResult
    func assertAIMessageVisible() -> Self {
        logger.step("Assert AI message (notFound/rateLimited/error) is visible") { _ in
            _ = self.wait.forExists(self.aiMessage, timeout: Wait.longTimeout)
            XCTAssertTrue(self.aiMessage.exists, "AI message element must be visible when AI lookup does not produce a card")
        }
        return self
    }

    @discardableResult
    func tapAIResultCard() -> PortionScreen {
        logger.step("Tap AI result card → portion picker") { _ in
            _ = self.aiResultCard.tapWhenHittable()
        }
        return PortionScreen()
    }
}
