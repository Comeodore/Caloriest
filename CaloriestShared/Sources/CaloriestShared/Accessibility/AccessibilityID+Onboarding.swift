extension AccessibilityID {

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
}

extension AccessibilityID.Onboarding.Username {

    public static func pillID(for state: UsernamePillState) -> String? {
        switch state {
        case .empty: nil
        case .available: pillAvailable
        case .taken: pillTaken
        case .short: pillShort
        case .invalid: pillInvalid
        }
    }
}

extension AccessibilityID.Onboarding.About {

    public static func sexButtonID(for sex: Sex) -> String {
        switch sex {
        case .male: sexMale
        case .female: sexFemale
        case .preferNotToSay: sexPreferNotToSay
        }
    }
}

extension AccessibilityID.Onboarding.Activity {

    public static func rowID(for level: ActivityLevel) -> String {
        switch level {
        case .sedentary: rowSedentary
        case .light: rowLight
        case .moderate: rowModerate
        case .active: rowActive
        case .veryActive: rowVeryActive
        }
    }
}

extension AccessibilityID.Onboarding.Goal {

    public static func cardID(for goal: Goal) -> String {
        switch goal {
        case .lose: cardLose
        case .maintain: cardMaintain
        case .gain: cardGain
        }
    }
}
