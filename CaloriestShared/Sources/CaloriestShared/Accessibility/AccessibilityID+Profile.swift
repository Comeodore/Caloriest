extension AccessibilityID {

    public enum Profile {
        public static let view = "profile.view"
        public static let identityCard = "profile.identityCard"
        public static let appearanceSegmented = "profile.appearance"
        public static let appearanceLight = "profile.appearance.light"
        public static let appearanceDark = "profile.appearance.dark"
        public static let appearanceSystem = "profile.appearance.system"
        public static let signOutButton = "profile.signOut"
        public static let signOutConfirm = "profile.signOut.confirm"
        public static let dailyTargetRow = "profile.dailyTarget.row"
        public static let dailyTargetCancel = "profile.dailyTarget.cancel"
        public static let dailyTargetSave = "profile.dailyTarget.save"
        public static let dailyTargetKcalField = "profile.dailyTarget.kcalField"
        public static let dailyTargetFromMacros = "profile.dailyTarget.fromMacros"
        public static let dailyTargetModeAuto = "profile.dailyTarget.mode.auto"
        public static let dailyTargetModeCustom = "profile.dailyTarget.mode.custom"
        public static let dailyTargetProteinField = "profile.dailyTarget.protein"
        public static let dailyTargetFatField = "profile.dailyTarget.fat"
        public static let dailyTargetCarbsField = "profile.dailyTarget.carbs"
    }
}

extension AccessibilityID.Profile {

    public static func appearanceButtonID(for value: String) -> String {
        switch value {
        case "light": appearanceLight
        case "dark": appearanceDark
        case "system": appearanceSystem
        default: preconditionFailure("Unknown appearance value: \(value)")
        }
    }
}
