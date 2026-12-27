import XCTest
@testable import Caloriest

@MainActor
final class RemotePickerTests: BaseTestCase {

    private let hit = MockFoodSearchClient.makeHit(slug: "silpo:milk", name: "Milk")
    private let picker = RemotePicker<String>()
    private var delivered: [String] = []

    private func pick(_ lookup: @escaping @MainActor () async -> RemotePick<String>) {
        picker.resolve(
            hit,
            with: lookup,
            onPicked: { [self] in delivered.append($0) },
            onIncomplete: { [self] in delivered.append($0.name ?? "") }
        )
    }

    func test_answerThatComesAfterTheUserLeft_isNotDelivered() async {
        let late: [RemotePick<String>] = [
            .picked("Milk"), .incomplete(ProductPrefill(name: "Milk")), .failed(message: "slow")
        ]
        for answer in late {
            let gate = AsyncGate()
            pick {
                await gate.wait()
                return answer
            }
            let task = picker.task
            XCTAssertEqual(picker.resolvingSlug, "silpo:milk")

            picker.cancel()
            await gate.open()
            await task?.value

            XCTAssertEqual(delivered, [])
            XCTAssertNil(picker.failure)
            XCTAssertNil(picker.resolvingSlug)
        }
    }

    func test_failedPick_isShown_andAnotherTryClearsIt() async {
        pick { .failed(message: "This is taking too long. Try again.") }
        await picker.task?.value
        XCTAssertEqual(picker.failure, RemotePickFailure(hit: hit, message: "This is taking too long. Try again."))
        XCTAssertNil(picker.resolvingSlug)

        pick { .picked("Milk") }
        XCTAssertNil(picker.failure)
        await picker.task?.value

        XCTAssertEqual(delivered, ["Milk"])
    }
}
