import Foundation

@Observable
final nonisolated class WeighInRouteCoordinator {

    var weighIn: Presented<WeightLogViewModel>?
    var openedMeasurement: MeasurementKind?
    var openedMeasurementsDay: CalendarDay? {
        didSet {
            if openedMeasurementsDay == nil { openedMeasurement = nil }
        }
    }
    var isMeasuring: Bool = false
    private(set) var isRequested: Bool = false
    private var isDeadlinePassed: Bool = false

    @MainActor
    func log(latestKg: Double?) {
        weighIn = Presented(WeightLogViewModel(initialKg: latestKg))
    }

    @MainActor
    func edit(_ sample: DaySample) {
        weighIn = Presented(WeightLogViewModel(initialKg: sample.value, day: sample.day))
    }

    @MainActor
    func request() {
        isRequested = true
        isDeadlinePassed = false
    }

    @MainActor
    func openRequested(isAppShown: Bool, latestKg: () -> Double?) async {
        guard isRequested, !isMeasuring else { return }
        openedMeasurementsDay = nil
        guard isAppShown, isDeadlinePassed || latestKg() != nil else { return }
        isRequested = false
        try? await Task.sleep(for: .seconds(AppMotion.Duration.weighInRoutePresent))
        guard !isMeasuring else {
            isRequested = true
            return
        }
        log(latestKg: latestKg())
    }

    @MainActor
    func passDeadline() async {
        guard isRequested else { return }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.weighInRouteDataDeadline))
        guard isRequested else { return }
        isDeadlinePassed = true
    }
}
