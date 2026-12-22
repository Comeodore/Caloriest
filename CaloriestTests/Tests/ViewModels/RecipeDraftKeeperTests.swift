import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class RecipeDraftKeeperTests: BaseTestCase {

    private var root: URL!
    private var dishes: MockDishRepository!
    private var images: MockRecipeImageRepository!

    override func setUpWithError() throws {
        try super.setUpWithError()
        root = .temporaryDirectory.appending(path: UUID().uuidString)
        dishes = MockDishRepository()
        images = MockRecipeImageRepository()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
        try super.tearDownWithError()
    }

    private func makeKeeper(uid: String = "user-1") -> RecipeDraftKeeper {
        let keeper = RecipeDraftKeeper(
            store: RecipeDraftStore(uid: uid, root: root),
            dishRepository: dishes,
            imageRepository: images
        )
        keeper.reload()
        return keeper
    }

    private func makeDraft(_ dish: Dish? = nil) -> RecipeDraftViewModel {
        guard let dish else { return RecipeDraftViewModel(dishRepository: dishes, imageRepository: images) }
        return RecipeDraftViewModel(dish: dish, dishRepository: dishes, imageRepository: images)
    }

    private func makeFilledDraft() -> RecipeDraftViewModel {
        let draft = makeDraft()
        draft.name = "Borscht"
        draft.setDescriptionText("Beets last")
        draft.isLiquid = true
        draft.appendIngredients([
            .makeMock(id: "beet", name: "Beet", barcode: "04820000000001"),
            .makeMock(id: nil, name: "Water")
        ])
        draft.setGrams(rowId: draft.rows[0].rowId, text: "400")
        draft.setCookedText("380")
        return draft
    }

    private func makeImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { _ in }
    }

    func test_newRecipe_isBackAfterTheAppWasClosed() throws {
        let draft = makeFilledDraft()
        makeKeeper().keep(draft.snapshot)

        let keeper = makeKeeper()
        let resumed = try XCTUnwrap(keeper.resume())

        XCTAssertEqual(keeper.unfinished?.name, "Borscht")
        XCTAssertFalse(resumed.isEditing)
        XCTAssertEqual(resumed.name, "Borscht")
        XCTAssertEqual(resumed.descriptionText, "Beets last")
        XCTAssertTrue(resumed.isLiquid)
        XCTAssertEqual(resumed.rows, draft.rows)
        XCTAssertEqual(resumed.cookedWeightG, 380)
        XCTAssertTrue(resumed.isDirty, "Cancel must still ask before it throws the recipe away")
    }

    func test_editedRecipe_isBackAsAnEditOfTheSameRecipe() async throws {
        let dish = Dish.makeMock(id: "dish-7", name: "Borscht", emoji: "🍲")
        let draft = makeDraft(dish)
        draft.name = "Red borscht"
        makeKeeper().keep(draft.snapshot)

        let resumed = try XCTUnwrap(makeKeeper().resume())
        XCTAssertTrue(resumed.isEditing)
        let saved = await resumed.save(uid: "user-1", history: [])

        XCTAssertTrue(saved)
        XCTAssertEqual(dishes.saveDishLastDish?.id, "dish-7")
        XCTAssertEqual(dishes.saveDishLastDish?.name, "Red borscht")
        XCTAssertEqual(dishes.saveDishLastDish?.emoji, "🍲")
    }

    func test_outdatedCookedWeight_isStillQuestionedAfterTheRestart() throws {
        let draft = makeFilledDraft()
        draft.setGrams(rowId: draft.rows[0].rowId, text: "450")
        XCTAssertTrue(draft.cookedWeightIsStale)
        makeKeeper().keep(draft.snapshot)

        XCTAssertTrue(try XCTUnwrap(makeKeeper().resume()).cookedWeightIsStale)
    }

    func test_untouchedDraft_isNotKept() {
        XCTAssertNil(makeDraft().snapshot)
        XCTAssertNil(makeDraft(.makeMock()).snapshot)
        XCTAssertNil(RecipeDraftViewModel(suggestedName: "Borscht", dishRepository: dishes, imageRepository: images).snapshot)
    }

    func test_savedRecipe_isNotOfferedAgain() async {
        let keeper = makeKeeper()
        let draft = makeDraft(.makeMock(name: "Borscht"))
        draft.name = "Red borscht"
        keeper.keep(draft.snapshot)

        let saved = await draft.save(uid: "user-1", history: [])
        keeper.close(draft)

        XCTAssertTrue(saved)
        XCTAssertNil(keeper.unfinished)
        XCTAssertNil(makeKeeper().resume())
    }

    func test_savedRecipe_isForgottenTogetherWithTheSave() async {
        let keeper = makeKeeper()
        let draft = makeFilledDraft()
        draft.setGrams(rowId: draft.rows[1].rowId, text: "100")
        keeper.keep(draft.snapshot)

        let saved = await keeper.save(draft, history: [])

        XCTAssertTrue(saved)
        XCTAssertNil(makeKeeper().unfinished)
    }

    func test_editOfARecipeDeletedMeanwhile_isNotOffered() async {
        let draft = makeDraft(.makeMock(id: "dish-7", name: "Borscht"))
        draft.name = "Red borscht"
        makeKeeper().keep(draft.snapshot)
        let keeper = makeKeeper()

        await keeper.refresh()
        XCTAssertNotNil(keeper.unfinished)

        dishes.deletedIds = ["dish-7"]
        await keeper.refresh()
        XCTAssertNil(keeper.unfinished)
        XCTAssertNil(keeper.resume())
    }

    func test_failedSave_keepsTheRecipe() async {
        dishes.saveDishHandler = { _, _, _ in throw URLError(.notConnectedToInternet) }
        let keeper = makeKeeper()
        let draft = makeDraft(.makeMock(name: "Borscht"))
        draft.name = "Red borscht"

        let saved = await draft.save(uid: "user-1", history: [])
        keeper.close(draft)

        XCTAssertFalse(saved)
        XCTAssertEqual(keeper.unfinished?.name, "Red borscht")
    }

    func test_discardedRecipe_isNotOfferedAgain() {
        let keeper = makeKeeper()
        let draft = makeFilledDraft()
        keeper.keep(draft.snapshot)

        draft.discard()
        keeper.close(draft)

        XCTAssertNil(keeper.unfinished)
        XCTAssertNil(makeKeeper().resume())
    }

    func test_uploadedPhoto_isKept_andDeletedWhenTheOfferIsDeclined() async throws {
        let draft = makeFilledDraft()
        draft.setPhoto(makeImage())
        await draft.awaitPhotoUploads()
        makeKeeper().keep(draft.snapshot)

        let keeper = makeKeeper()
        let resumed = try XCTUnwrap(keeper.resume())
        XCTAssertEqual(resumed.photo.uploadedURL, draft.photo.uploadedURL)

        await keeper.discard()?.value

        XCTAssertEqual(images.deletedIds, ["mock-upload-id-1"])
        XCTAssertNil(keeper.unfinished)
    }

    func test_discardingAnEdit_keepsThePhotoOfTheRecipe() async {
        let url = "https://caloriest-api.comeodore.services/v1/recipe-image/old"
        let draft = makeDraft(.makeMock(name: "Borscht", imageURL: url))
        draft.setPhoto(makeImage())
        await draft.awaitPhotoUploads()
        let keeper = makeKeeper()
        keeper.keep(draft.snapshot)

        await keeper.discard()?.value

        XCTAssertEqual(images.deletedIds, ["mock-upload-id-1"])
    }

    func test_photoThatWasNotSentYet_isSentAfterTheRestart() async throws {
        images.uploadHandler = { _ in throw RecipeImageError.offline }
        let draft = makeFilledDraft()
        draft.setPhoto(makeImage())
        await draft.awaitPhotoUploads()
        XCTAssertTrue(draft.photo.isFailed)
        let first = makeKeeper()
        first.keep(draft.snapshot)
        first.keepPhoto(draft.unsentPhoto)

        images.uploadHandler = nil
        let resumed = try XCTUnwrap(makeKeeper().resume())
        await resumed.awaitPhotoUploads()

        XCTAssertNotNil(resumed.photo.uploadedURL)
        XCTAssertNil(resumed.unsentPhoto)
    }

    func test_anotherUser_doesNotSeeTheRecipe() {
        makeKeeper(uid: "user-1").keep(makeFilledDraft().snapshot)

        XCTAssertNil(makeKeeper(uid: "user-2").unfinished)
    }

    func test_unreadableFile_isNoRecipe() throws {
        let folder = root.appending(path: "RecipeDraft/user-1")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: folder.appending(path: "draft.json"))

        XCTAssertNil(makeKeeper().unfinished)
        XCTAssertNil(makeKeeper().resume())
    }
}
