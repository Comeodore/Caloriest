import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class HintWithdrawalTests: BaseTestCase {

    private enum Host: CaseIterable {
        case mainButton
        case saveButton
        case header
    }

    @Observable
    final nonisolated class Model {
        var hint: FormHint?
        var problem: String?
        var isOnScreen = false
        var problemsFollowed = 0
    }

    private struct Screen: View {
        @Bindable var model: Model
        let host: Host

        var body: some View {
            Group {
                switch host {
                case .mainButton: FormMainButton(title: "Next", problem: model.problem) {}
                case .saveButton: SaveToolbarButton(problem: model.problem, onProblem: {}, onSave: {})
                case .header: SheetHeader(title: "Edit", ctaTitle: "Save", ctaProblem: model.problem)
                }
            }
            .hintToast($model.hint)
            .onAppear { model.isOnScreen = true }
            .onChange(of: model.problem) { model.problemsFollowed += 1 }
        }
    }

    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        window?.rootViewController = nil
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    private func show(_ host: Host, problem: String, hint: FormHint) async throws -> Model {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window?.isHidden = true
        window = UIWindow(windowScene: scene)
        let model = Model()
        model.problem = problem
        window.rootViewController = UIHostingController(rootView: Screen(model: model, host: host))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        await pollUntil(timeout: 10) { model.isOnScreen }
        model.hint = hint
        return model
    }

    private func change(_ model: Model, to problem: String?) async {
        model.problem = problem
        await pollUntil(timeout: 10) { model.problemsFollowed == 1 }
    }

    func test_hintLeaves_whenItsProblemIsGone() async throws {
        for host in Host.allCases {
            let model = try await show(host, problem: "Enter an amount", hint: .problem("Enter an amount"))
            await change(model, to: nil)
            XCTAssertNil(model.hint, "\(host)")
        }
    }

    func test_hintLeaves_whenAnotherProblemTakesItsPlace() async throws {
        for host in Host.allCases {
            let model = try await show(host, problem: "Enter an amount", hint: .problem("Enter an amount"))
            await change(model, to: "Enter a name")
            XCTAssertNil(model.hint, "\(host)")
        }
    }

    func test_anotherHintStays_whenTheProblemOfTheButtonIsGone() async throws {
        for host in Host.allCases {
            let other = FormHint.note("Already in the recipe")
            let model = try await show(host, problem: "Enter an amount", hint: other)
            await change(model, to: nil)
            XCTAssertEqual(model.hint, other, "\(host)")
        }
    }
}
