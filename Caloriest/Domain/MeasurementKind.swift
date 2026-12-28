import Foundation

nonisolated enum MeasurementKind: CaseIterable, Identifiable {

    enum Region: CaseIterable {
        case torso
        case arms
        case legs

        var parts: [Part] {
            Part.allCases.filter { $0.region == self }
        }

        var title: String {
            switch self {
            case .torso: String(localized: "Torso")
            case .arms: String(localized: "Arms")
            case .legs: String(localized: "Legs")
            }
        }
    }

    enum Part: CaseIterable {
        case neck
        case shoulders
        case chest
        case waist
        case hips
        case biceps
        case forearm
        case wrist
        case thigh
        case calf

        var kinds: [MeasurementKind] {
            MeasurementKind.allCases.filter { $0.part == self }
        }

        var region: Region {
            switch self {
            case .neck, .shoulders, .chest, .waist, .hips: .torso
            case .biceps, .forearm, .wrist: .arms
            case .thigh, .calf: .legs
            }
        }

        var title: String {
            switch self {
            case .neck: String(localized: "Neck")
            case .shoulders: String(localized: "Shoulders")
            case .chest: String(localized: "Chest")
            case .waist: String(localized: "Waist")
            case .hips: String(localized: "Hips")
            case .biceps: String(localized: "Biceps")
            case .forearm: String(localized: "Forearm")
            case .wrist: String(localized: "Wrist")
            case .thigh: String(localized: "Thigh")
            case .calf: String(localized: "Calf")
            }
        }
    }

    enum Side {
        case left
        case right

        var letter: String {
            switch self {
            case .left: String(localized: "L", comment: "One letter for the left side of the body")
            case .right: String(localized: "R", comment: "One letter for the right side of the body")
            }
        }
    }

    case neck
    case shoulders
    case chest
    case waist
    case hips
    case bicepsLeft
    case bicepsRight
    case forearmLeft
    case forearmRight
    case wristLeft
    case wristRight
    case thighLeft
    case thighRight
    case calfLeft
    case calfRight

    var id: Self {
        self
    }

    var part: Part {
        switch self {
        case .neck: .neck
        case .shoulders: .shoulders
        case .chest: .chest
        case .waist: .waist
        case .hips: .hips
        case .bicepsLeft, .bicepsRight: .biceps
        case .forearmLeft, .forearmRight: .forearm
        case .wristLeft, .wristRight: .wrist
        case .thighLeft, .thighRight: .thigh
        case .calfLeft, .calfRight: .calf
        }
    }

    var side: Side? {
        switch self {
        case .neck, .shoulders, .chest, .waist, .hips: nil
        case .bicepsLeft, .forearmLeft, .wristLeft, .thighLeft, .calfLeft: .left
        case .bicepsRight, .forearmRight, .wristRight, .thighRight, .calfRight: .right
        }
    }

    var title: String {
        switch side {
        case nil: part.title
        case .left: String(localized: "\(part.title), left")
        case .right: String(localized: "\(part.title), right")
        }
    }
}
