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
