public nonisolated enum SyncedTable: String, Codable, CaseIterable, CodingKeyRepresentable, Sendable {

    case foods
    case recipes
    case profiles
    case dailyTargets
    case weights
    case diaryEntries

    static let writeOrder = allCases
    static let deleteOrder: [SyncedTable] = [.diaryEntries, .recipes, .foods, .weights, .dailyTargets]

    var isReplacedByInsert: Bool {
        self == .profiles || self == .dailyTargets || self == .weights
    }

    var row: any SyncedRow.Type {
        switch self {
        case .profiles: Profile.self
        case .dailyTargets: DailyTarget.self
        case .weights: Weight.self
        case .foods: Food.self
        case .recipes: Recipe.self
        case .diaryEntries: DiaryEntry.self
        }
    }
}
