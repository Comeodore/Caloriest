import Foundation

public enum UITestLaunchArgument: String, CaseIterable, Sendable {
    case uiTesting = "--ui-testing"
    case resetState = "--reset-state"
    case disableAnimations = "--disable-animations"
    case skipOnboarding = "--skip-onboarding"
    case mockSignedIn = "--mock-signed-in"
    case mockSignedOut = "--mock-signed-out"
    case bypassFirebase = "--bypass-firebase"
    case seedDiaryFixture = "--seed-diary-fixture"
    case seedDiaryFixtureLarge = "--seed-diary-fixture-large"
    case seedRecipesFixture = "--seed-recipes-fixture"
    case seedIngredientHistoryFixture = "--seed-ingredient-history-fixture"
    case mockUsernameAvailable = "--mock-username-available"
    case mockFoodSearchResults = "--mock-food-search-results"
    case holdLaunch = "--hold-launch"
}

public enum UITestLaunchEnvironment: String, CaseIterable, Sendable {
    case mockUid = "CALORIEST_MOCK_UID"
    case mockUsername = "CALORIEST_MOCK_USERNAME"
    case mockDisplayName = "CALORIEST_MOCK_DISPLAY_NAME"
    case mockProfileCompleteRaw = "CALORIEST_MOCK_PROFILE_COMPLETE"
    case fixedNowISO = "CALORIEST_FIXED_NOW_ISO"
    case undoWindowMs = "CALORIEST_UNDO_WINDOW_MS"
    case coldDayDelayMs = "CALORIEST_COLD_DAY_DELAY_MS"
    case mockAIState = "CALORIEST_MOCK_AI_STATE"
    case mockAIDelayMs = "CALORIEST_MOCK_AI_DELAY_MS"
}
