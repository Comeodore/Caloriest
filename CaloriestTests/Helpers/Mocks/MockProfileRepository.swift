import Foundation
@testable import Caloriest

final nonisolated class MockProfileRepository: ProfileRepositoryProtocol {

    var commitOnboardingError: Error?
    private(set) var commitOnboardingCallCount = 0
    private(set) var commitOnboardingLastUid: String?
    private(set) var commitOnboardingLastDisplayName: String?
    private(set) var commitOnboardingLastProfile: PrivateProfile?
    private(set) var commitOnboardingLastCurrentWeightKg: Double?
    private(set) var commitOnboardingLastToday: CalendarDay?

    var updateDailyTargetError: Error?
    private(set) var updateDailyTargetCallCount = 0
    private(set) var updateDailyTargetLastUid: String?
    private(set) var updateDailyTargetLastDailyKcal: Int?
    private(set) var updateDailyTargetLastMacrosG: MacroTargetsG?
    private(set) var updateDailyTargetLastMacroSplit: MacroSplit?

    var purgeUserDataError: Error?
    private(set) var purgeUserDataCallCount = 0
    private(set) var purgeUserDataLastUid: String?

    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws {
        commitOnboardingCallCount += 1
        commitOnboardingLastUid = uid
        commitOnboardingLastDisplayName = displayName
        commitOnboardingLastProfile = profile
        commitOnboardingLastCurrentWeightKg = currentWeightKg
        commitOnboardingLastToday = today
        if let commitOnboardingError {
            throw commitOnboardingError
        }
    }

    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws {
        updateDailyTargetCallCount += 1
        updateDailyTargetLastUid = uid
        updateDailyTargetLastDailyKcal = dailyKcal
        updateDailyTargetLastMacrosG = macrosG
        updateDailyTargetLastMacroSplit = macroSplit
        if let updateDailyTargetError {
            throw updateDailyTargetError
        }
    }

    func purgeUserData(uid: String) async throws {
        purgeUserDataCallCount += 1
        purgeUserDataLastUid = uid
        if let purgeUserDataError {
            throw purgeUserDataError
        }
    }
}
