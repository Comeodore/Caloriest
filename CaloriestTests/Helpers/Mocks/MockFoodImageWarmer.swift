import Foundation
@testable import Caloriest

final nonisolated class MockFoodImageWarmer: FoodImageWarming {

    func warm(urls: [URL], deadline: TimeInterval) async {}
}
