import Foundation

public enum AccessibilityID {

    public enum Welcome {
        public static let view = "welcome.view"
        public static let continueButton = "welcome.continue"
    }

    public enum Onboarding {

        public enum Header {
            public static let backButton = "onboarding.header.back"
            public static let progressStrip = "onboarding.header.progress"
        }

        public enum Username {
            public static let textField = "onboarding.username.field"
            public static let continueButton = "onboarding.username.continue"
            public static let pillAvailable = "onboarding.username.pill.available"
            public static let pillTaken = "onboarding.username.pill.taken"
            public static let pillShort = "onboarding.username.pill.short"
            public static let pillInvalid = "onboarding.username.pill.invalid"
        }

        public enum About {
            public static let sexSegmented = "onboarding.about.sex"
            public static let sexMale = "onboarding.about.sex.male"
            public static let sexFemale = "onboarding.about.sex.female"
            public static let sexPreferNotToSay = "onboarding.about.sex.preferNotToSay"
            public static let yearWheel = "onboarding.about.yearWheel"
            public static let yearWheelDoneButton = "onboarding.about.yearWheel.done"
            public static let continueButton = "onboarding.about.continue"
        }

        public enum Body {
            public static let heightField = "onboarding.body.height"
            public static let weightField = "onboarding.body.weight"
            public static let continueButton = "onboarding.body.continue"
        }

        public enum Activity {
            public static let rowSedentary = "onboarding.activity.sedentary"
            public static let rowLight = "onboarding.activity.light"
            public static let rowModerate = "onboarding.activity.moderate"
            public static let rowActive = "onboarding.activity.active"
            public static let rowVeryActive = "onboarding.activity.veryActive"
            public static let continueButton = "onboarding.activity.continue"
        }

        public enum Goal {
            public static let cardLose = "onboarding.goal.lose"
            public static let cardMaintain = "onboarding.goal.maintain"
            public static let cardGain = "onboarding.goal.gain"
            public static let continueButton = "onboarding.goal.continue"
        }

        public enum Pace {
            public static let targetWeightField = "onboarding.pace.targetWeight"
            public static let slider = "onboarding.pace.slider"
            public static let continueButton = "onboarding.pace.continue"
        }

        public enum Reveal {
            public static let kcalHero = "onboarding.reveal.kcal"
            public static let formulaChip = "onboarding.reveal.formula"
            public static let macroRow = "onboarding.reveal.macros"
            public static let floorToast = "onboarding.reveal.floorToast"
            public static let startButton = "onboarding.reveal.start"
        }
    }

    public enum Calories {
        public static let view = "calories.view"
        public static let titleRow = "calories.title"
        public static let heroCard = "calories.hero"
        public static let weekNav = "calories.weekNav"
        public static let mealBreakfast = "calories.meal.breakfast"
        public static let mealLunch = "calories.meal.lunch"
        public static let mealDinner = "calories.meal.dinner"
        public static let mealOther = "calories.meal.other"
        public static let undoToast = "calories.undoToast"
        public static let undoButton = "calories.undoToast.undo"

        public enum WeekNav {
            public static let currentDayCell = "calories.weekNav.currentDay"
        }
    }

    public enum MealSection {
        public static let header = "mealSection.header"
        public static let addButton = "mealSection.add"
        public static let rowPrefix = "mealSection.row"
    }

    public enum AddFoodSheet {
        public static let sheet = "addFoodSheet.sheet"
        public static let dismissButton = "addFoodSheet.dismiss"

        public enum Search {
            public static let field = "addFoodSheet.search.field"
            public static let submitButton = "addFoodSheet.search.submit"
            public static let clearButton = "addFoodSheet.search.clear"
            public static let tabLibrary = "addFoodSheet.search.tab.library"
            public static let tabRecent = "addFoodSheet.search.tab.recent"
            public static let tabFavorites = "addFoodSheet.search.tab.favorites"
            public static let resultsList = "addFoodSheet.search.results"
            public static let emptyState = "addFoodSheet.search.empty"
        }

        public enum Scan {
            public static let viewfinder = "addFoodSheet.scan.viewfinder"
            public static let torchToggle = "addFoodSheet.scan.torch"
            public static let permissionDeniedState = "addFoodSheet.scan.permissionDenied"
            public static let notFoundState = "addFoodSheet.scan.notFound"
        }

        public enum QuickAdd {
            public static let nameField = "addFoodSheet.quickAdd.name"
            public static let kcalField = "addFoodSheet.quickAdd.kcal"
            public static let proteinField = "addFoodSheet.quickAdd.protein"
            public static let fatField = "addFoodSheet.quickAdd.fat"
            public static let carbsField = "addFoodSheet.quickAdd.carbs"
            public static let saveButton = "addFoodSheet.quickAdd.save"
        }

        public enum Portion {
            public static let gramsField = "addFoodSheet.portion.grams"
            public static let stepperMinus = "addFoodSheet.portion.minus"
            public static let stepperPlus = "addFoodSheet.portion.plus"
            public static let livePreview = "addFoodSheet.portion.preview"
            public static let addButton = "addFoodSheet.portion.add"
        }
    }

    public enum Profile {
        public static let view = "profile.view"
        public static let identityCard = "profile.identityCard"
        public static let appearanceSegmented = "profile.appearance"
        public static let appearanceLight = "profile.appearance.light"
        public static let appearanceDark = "profile.appearance.dark"
        public static let appearanceSystem = "profile.appearance.system"
        public static let signOutButton = "profile.signOut"
        public static let signOutConfirm = "profile.signOut.confirm"
    }

    public enum TabBar {
        public static let view = "tabBar.view"
        public static let tabCalories = "tabBar.calories"
        public static let tabProfile = "tabBar.profile"
    }
}
