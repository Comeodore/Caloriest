import GRDB

public nonisolated struct Dataset: Codable, Equatable, Sendable {

    public var foods: [Food] = []
    public var recipes: [Recipe] = []
    public var profiles: [Profile] = []
    public var dailyTargets: [DailyTarget] = []
    public var weights: [Weight] = []
    public var measurements: [Measurements] = []
    public var diaryEntries: [DiaryEntry] = []

    public init() {}

    init(from db: Database) throws {
        foods = try Food.read(nil, in: db)
        recipes = try Recipe.read(nil, in: db)
        profiles = try Profile.read(nil, in: db)
        dailyTargets = try DailyTarget.read(nil, in: db)
        weights = try Weight.read(nil, in: db)
        measurements = try Measurements.read(nil, in: db)
        diaryEntries = try DiaryEntry.read(nil, in: db)
    }

    func wire() throws -> [SyncedTable: [WireObject]] {
        try [
            .foods: foods.map { try $0.wire() },
            .recipes: recipes.map { try $0.wire() },
            .profiles: profiles.map { try $0.wire() },
            .dailyTargets: dailyTargets.map { try $0.wire() },
            .weights: weights.map { try $0.wire() },
            .measurements: measurements.map { try $0.wire() },
            .diaryEntries: diaryEntries.map { try $0.wire() }
        ]
    }
}
