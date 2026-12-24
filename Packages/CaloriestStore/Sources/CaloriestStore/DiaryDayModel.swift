import Foundation
import GRDB
import Observation

@Observable
public final nonisolated class DiaryDayModel {

    public private(set) var lines: [DiaryLine] = []
    public private(set) var hasFailed = false

    @ObservationIgnored private let store: Store
    @ObservationIgnored private var observation: AnyDatabaseCancellable?

    public init(store: Store) {
        self.store = store
    }

    @MainActor
    public func show(_ day: CalendarDay) {
        observation = store.observe(.day(day)) { [weak self] _ in
            self?.hasFailed = true
        } onChange: { [weak self] lines in
            self?.lines = lines
        }
    }
}
