import Foundation
import OSLog
import UIKit

@Observable
final nonisolated class RecipeDraftViewModel {

    enum PhotoState: Equatable {

        case none
        case uploading(UIImage)
        case uploaded(id: String?, url: String, image: UIImage?)
        case failed(UIImage)

        var stagedImage: UIImage? {
            switch self {
            case .none: nil
            case let .uploading(image): image
            case let .uploaded(_, _, image): image
            case let .failed(image): image
            }
        }

        var uploadedURL: String? {
            guard case let .uploaded(_, url, _) = self else { return nil }
            return url
        }

        var isUploading: Bool {
            if case .uploading = self { return true }
            return false
        }

        var isFailed: Bool {
            if case .failed = self { return true }
            return false
        }

        var hasPhoto: Bool {
            if case .none = self { return false }
            return true
        }
    }

    enum PhotoSaveOutcome: Equatable {
        case dropped
        case keptPrevious
    }

    enum SaveError: Error, Equatable, LocalizedError {
        case commitFailed(String)

        var errorDescription: String? {
            switch self {
            case .commitFailed:
                String(localized: "Couldn't save the recipe. Please try again.")
            }
        }
    }

    struct Row: Identifiable, Equatable, Codable {

        let rowId: UUID
        var ingredientId: String?
        var name: String
        var brand: String?
        var gramsText: String
        var per100g: CachedMacros
        var isLiquid: Bool
        var emoji: String?
        var imageURL: String?
        var barcode: String?
        var source: FoodSource?

        var id: UUID {
            rowId
        }

        var gramsValue: Double? {
            guard !gramsText.isEmpty, let parsed = Double(gramsText) else { return nil }
            return parsed
        }

        var kcalForGrams: Double? {
            guard let gramsValue else { return nil }
            return RecipeMath.kcal(grams: gramsValue, per100g: per100g)
        }

        var isInvalid: Bool {
            guard let gramsValue else { return false }
            return !RecipeMath.gramsRange.contains(gramsValue)
        }

        var isFilled: Bool {
            guard let gramsValue else { return false }
            return RecipeMath.gramsRange.contains(gramsValue)
        }

        var identity: IngredientIdentity {
            IngredientIdentity(barcode: barcode, name: name, brand: brand)
        }
    }

    enum CookedProblem: Equatable {
        case outOfRange
        case doubtful
    }

    struct PendingRowDeletion: Identifiable {

        let id: UUID
        let row: Row
        let index: Int
    }

    private struct RowSignature: Equatable {
        let name: String
        let brand: String?
        let gramsText: String
    }

    private enum PhotoSignature: Equatable {
        case none
        case staged(UIImage)
        case uploaded(String)
    }

    private struct Signature: Equatable {
        let name: String
        let descriptionText: String
        let photo: PhotoSignature
        let isLiquid: Bool
        let cookedWeightG: Double?
        let rows: [RowSignature]
    }

    static let nameMaxLength = 60
    static let descriptionMaxLength = RecipeMath.descriptionLengthRange.upperBound
    static let maxGramsDigits = 5
    static let maxCookedDigits = 6

    private static let logger: Logger = .caloriest(.recipe)

    var name: String
    var isLiquid: Bool
    private(set) var descriptionText: String
    private(set) var photo: PhotoState = .none
    private(set) var photoSaveOutcome: PhotoSaveOutcome?
    private(set) var photoUploadTask: Task<String?, Never>?
    private(set) var photoCleanupTask: Task<Void, Never>?
    private(set) var unsentPhoto: Data?
    @ObservationIgnored var photoWait: Duration = .seconds(5)
    private(set) var rows: [Row]
    private(set) var cookedWeightText: String
    private(set) var cookedWeightG: Double?
    private(set) var highlightedRowId: UUID?
    private(set) var pendingRowDeletion: PendingRowDeletion?
    private(set) var saving: Bool = false
    private(set) var saveError: SaveError?
    private(set) var cookedProblemPulse: Int = 0
    private var rawWeightWhenWeighed: Double?
    private var questionedCookedText: String?

    private let editingDish: Dish?
    private let emojiSeed: String?
    private let baseline: Signature
    private let dishRepository: DishRepositoryProtocol
    private let imageRepository: RecipeImageRepositoryProtocol
    private var attention: RowAttention?
    private var isFinished = false
    private var previousImageURL: String?
    private var sessionUploadedImageIds: [String] = []
    private var photoUploadTasks: [Int: Task<String?, Never>] = [:]
    private var discardedUploadTasks: [Task<String?, Never>] = []
    private var photoPickToken: Int = 0
    private var highlightTask: Task<Void, Never>?
    private var rowDeletionTask: Task<Void, Never>?

    init(
        suggestedName: String = "",
        dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository(),
        imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        self.dishRepository = dishRepository
        self.imageRepository = imageRepository
        editingDish = nil
        emojiSeed = nil
        name = suggestedName
        descriptionText = ""
        isLiquid = false
        rows = []
        cookedWeightText = ""
        cookedWeightG = nil
        baseline = Self.signature(
            name: suggestedName,
            descriptionText: "",
            photo: .none,
            isLiquid: false,
            cookedWeightG: nil,
            rows: []
        )
    }

    init(
        dish: Dish,
        dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository(),
        imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        self.dishRepository = dishRepository
        self.imageRepository = imageRepository
        editingDish = dish
        emojiSeed = dish.emoji
        name = dish.name
        descriptionText = dish.descriptionText ?? ""
        isLiquid = dish.isLiquid ?? false
        let loadedRows = dish.ingredients.map(Row.init(snapshot:))
        rows = loadedRows
        cookedWeightG = dish.cookedWeightG
        cookedWeightText = dish.cookedWeightG.map(Self.weightText(from:)) ?? ""
        rawWeightWhenWeighed = Self.rawWeight(of: loadedRows)
        let loadedPhoto = Self.seededPhoto(from: dish.imageURL)
        photo = loadedPhoto
        previousImageURL = dish.imageURL
        baseline = Self.signature(
            name: dish.name,
            descriptionText: dish.descriptionText ?? "",
            photo: loadedPhoto,
            isLiquid: dish.isLiquid ?? false,
            cookedWeightG: dish.cookedWeightG,
            rows: loadedRows
        )
    }

    convenience init(
        snapshot: RecipeDraftSnapshot,
        unsentPhoto: UIImage? = nil,
        dishRepository: DishRepositoryProtocol = RepositoryFactory.dishRepository(),
        imageRepository: RecipeImageRepositoryProtocol = RepositoryFactory.recipeImageRepository()
    ) {
        if let original = snapshot.original {
            self.init(dish: original.dish, dishRepository: dishRepository, imageRepository: imageRepository)
        } else {
            self.init(dishRepository: dishRepository, imageRepository: imageRepository)
        }
        name = snapshot.name
        isLiquid = snapshot.isLiquid
        descriptionText = snapshot.descriptionText
        rows = snapshot.rows
        setCookedText(snapshot.cookedWeightText)
        rawWeightWhenWeighed = snapshot.rawWeightWhenWeighed
        photo = Self.seededPhoto(from: snapshot.photoURL ?? snapshot.previousImageURL)
        previousImageURL = snapshot.previousImageURL
        sessionUploadedImageIds = snapshot.uploadedImageIds
        if let unsentPhoto {
            setPhoto(unsentPhoto)
        }
    }

    var snapshot: RecipeDraftSnapshot? {
        guard !isFinished, isDirty || !sessionUploadedImageIds.isEmpty else { return nil }
        return RecipeDraftSnapshot(
            original: editingDish.flatMap(RecipeDraftSnapshot.Original.init),
            name: name,
            descriptionText: descriptionText,
            isLiquid: isLiquid,
            rows: rows,
            cookedWeightText: cookedWeightText,
            rawWeightWhenWeighed: rawWeightWhenWeighed,
            photoURL: photo.uploadedURL,
            previousImageURL: previousImageURL,
            uploadedImageIds: sessionUploadedImageIds
        )
    }

    var isEditing: Bool {
        editingDish != nil
    }

    var portions: [RecipeIngredientPortion] {
        rows.map { RecipeIngredientPortion(grams: $0.gramsValue ?? 0, per100g: $0.per100g) }
    }

    var rawWeight: Double {
        Self.rawWeight(of: rows)
    }

    private static func rawWeight(of rows: [Row]) -> Double {
        rows.reduce(0) { $0 + ($1.gramsValue ?? 0) }
    }

    var totals: CachedMacros {
        RecipeMath.totals(of: portions)
    }

    var effectiveWeight: Double {
        RecipeMath.effectiveWeight(rawWeight: rawWeight, cookedWeightG: cookedWeightG)
    }

    var per100g: CachedMacros {
        RecipeMath.per100g(totals: totals, effectiveWeight: effectiveWeight)
    }

    var isFixed: Bool {
        RecipeMath.isFixed(cookedWeightG: cookedWeightG)
    }

    var cookedDraftValue: Double? {
        guard !cookedWeightText.isEmpty else { return nil }
        return Double(cookedWeightText)
    }

    var cookedProblem: CookedProblem? {
        guard let typed = cookedDraftValue else { return nil }
        guard RecipeMath.cookedWeightRange.contains(typed) else { return .outOfRange }
        return RecipeMath.cookedWarn(cooked: typed, raw: rawWeight) ? .doubtful : nil
    }

    func showsCookedProblem(whileTyping: Bool) -> Bool {
        guard let typed = cookedDraftValue else { return false }
        guard cookedProblem == .outOfRange || needsCookedConfirmation else { return false }
        return !whileTyping || typed > rawWeight
    }

    var needsCookedConfirmation: Bool {
        guard cookedProblem == .doubtful else { return false }
        let unchangedSinceSaved = cookedWeightG == editingDish?.cookedWeightG && rawWeight == editingDish?.rawWeightG
        return !unchangedSinceSaved
    }

    var cookedWeightIsStale: Bool {
        guard cookedWeightG != nil, let rawWeightWhenWeighed else { return false }
        return rawWeightWhenWeighed != rawWeight
    }

    var canProceedFromName: Bool {
        name.trimmedNonEmpty != nil
    }

    var canProceedFromIngredients: Bool {
        ingredientsProblem == nil
    }

    var canSave: Bool {
        canProceedFromName && canProceedFromIngredients && cookedProblem != .outOfRange
    }

    var isDirty: Bool {
        Self.signature(
            name: name,
            descriptionText: descriptionText,
            photo: photo,
            isLiquid: isLiquid,
            cookedWeightG: cookedWeightG,
            rows: rows
        ) != baseline
    }

    func setDescriptionText(_ raw: String) {
        let capped = String(raw.prefix(Self.descriptionMaxLength))
        guard descriptionText != capped else { return }
        descriptionText = capped
    }

    func setPhoto(_ image: UIImage) {
        discardPendingUploads()
        photoPickToken &+= 1
        let token = photoPickToken
        unsentPhoto = nil
        photo = .uploading(image)
        let task = Task { @MainActor in
            await self.runPhotoUpload(image: image, token: token)
        }
        photoUploadTasks[token] = task
        photoUploadTask = task
    }

    func retryPhotoUpload() {
        guard case let .failed(image) = photo else { return }
        setPhoto(image)
    }

    func removePhoto() {
        guard photo.hasPhoto else { return }
        discardPendingUploads()
        photoPickToken &+= 1
        previousImageURL = nil
        unsentPhoto = nil
        photo = .none
    }

    func discard() {
        isFinished = true
        let pending = Array(photoUploadTasks.values) + discardedUploadTasks
        let ids = sessionUploadedImageIds
        sessionUploadedImageIds = []
        discardedUploadTasks = []
        photoUploadTasks = [:]
        photoUploadTask = nil
        startCleanup(keeping: nil, awaiting: pending, ids: ids)
    }

    @MainActor
    func awaitPhotoUploads() async {
        var awaited: Set<Task<String?, Never>> = []
        while let next = photoUploadTasks.values.first(where: { !awaited.contains($0) }) {
            _ = await next.value
            awaited.insert(next)
        }
    }

    func appendIngredients(_ ingredients: [Ingredient]) {
        let newRows = ingredients.map(Row.init(history:))
        rows.append(contentsOf: newRows)
        attention = newRows.first.map { RowAttention(rowId: $0.rowId, alreadyAddedName: nil) }
    }

    func pointToExistingRow(_ row: Row) {
        attention = RowAttention(rowId: row.rowId, alreadyAddedName: row.name)
        highlightRow(row.rowId)
    }

    func takeAttention() -> RowAttention? {
        defer { attention = nil }
        return attention
    }

    func linkRow(_ rowId: UUID, toIngredientId ingredientId: String) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        guard rows[index].ingredientId == nil else { return }
        rows[index].ingredientId = "\(FirestorePaths.ingredientsCollection)/\(ingredientId)"
    }

    func setGrams(rowId: UUID, text: String) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        let sanitized = Self.sanitizedGrams(text)
        guard rows[index].gramsText != sanitized else { return }
        rows[index].gramsText = sanitized
    }

    func deleteRow(rowId: UUID) {
        guard let index = rows.firstIndex(where: { $0.rowId == rowId }) else { return }
        let row = rows.remove(at: index)
        rowDeletionTask?.cancel()
        let pendingId = UUID()
        pendingRowDeletion = PendingRowDeletion(id: pendingId, row: row, index: index)
        let window: Duration = .seconds(4)
        rowDeletionTask = Task { @MainActor in
            try? await Task.sleep(for: window)
            if Task.isCancelled { return }
            guard self.pendingRowDeletion?.id == pendingId else { return }
            self.pendingRowDeletion = nil
        }
    }

    func undoRowDeletion() {
        guard let pending = pendingRowDeletion else { return }
        rowDeletionTask?.cancel()
        rowDeletionTask = nil
        pendingRowDeletion = nil
        rows.insert(pending.row, at: min(pending.index, rows.count))
    }

    func row(matching identity: IngredientIdentity) -> Row? {
        rows.first { $0.identity.matches(identity) }
    }

    func highlightRow(_ rowId: UUID) {
        highlightTask?.cancel()
        highlightedRowId = rowId
        highlightTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1400))
            if Task.isCancelled { return }
            self.highlightedRowId = nil
        }
    }

    func setCookedText(_ raw: String) {
        let sanitized = Self.sanitizedCooked(raw)
        guard cookedWeightText != sanitized else { return }
        cookedWeightText = sanitized
        cookedWeightG = cookedProblem == nil ? cookedDraftValue : nil
        rawWeightWhenWeighed = rawWeight
    }

    func finishCookedWeight() {
        if cookedProblem == .outOfRange {
            cookedWeightG = nil
        } else {
            cookedWeightG = cookedDraftValue
        }
        guard questionedCookedText != cookedWeightText else { return }
        questionedCookedText = cookedWeightText
        if showsCookedProblem(whileTyping: false) {
            cookedProblemPulse &+= 1
        }
    }

    func buildDish() -> Dish {
        let snapshots = rows.map { row in
            DishIngredient(
                ingredientId: row.ingredientId,
                name: row.name,
                brand: row.brand,
                grams: row.gramsValue ?? 0,
                per100g: row.per100g,
                isLiquid: row.isLiquid,
                emoji: row.emoji,
                imageURL: row.imageURL,
                source: row.source
            )
        }
        return Dish(
            id: editingDish?.id,
            name: name.trimmed,
            descriptionText: descriptionText.trimmedNonEmpty,
            emoji: emojiSeed ?? rows.first?.emoji,
            imageURL: resolvedImageURL,
            ingredients: snapshots,
            rawWeightG: rawWeight,
            cookedWeightG: cookedWeightG,
            totals: totals,
            per100g: per100g,
            isLiquid: isLiquid,
            createdAt: editingDish?.createdAt,
            updatedAt: nil
        )
    }

    @MainActor
    func save(uid: String, history: [Ingredient]) async -> Bool {
        guard canSave, !saving, !isFinished else {
            return false
        }
        saving = true
        saveError = nil
        photoSaveOutcome = nil
        await waitForPhoto()
        guard !isFinished else {
            saving = false
            return false
        }
        let dish = buildDish()
        let outcome = photoOutcome(savedImageURL: dish.imageURL)
        do {
            _ = try await dishRepository.saveDishUpsertingIngredients(dish: dish, history: history, uid: uid)
            saving = false
            isFinished = true
            photoSaveOutcome = outcome
            startPhotoCleanup(savedImageURL: dish.imageURL, uid: uid)
            return true
        } catch {
            saving = false
            saveError = .commitFailed(error.localizedDescription)
            Self.logger.error("[Recipe] draft.save failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    @MainActor
    private func waitForPhoto() async {
        do {
            try await ProxyDeadline.run(photoWait) { await self.awaitPhotoUploads() }
        } catch {
            Self.logger.error("[Recipe] draft.save goes on without the photo: \(String(describing: error), privacy: .public)")
        }
    }

    @MainActor
    private func runPhotoUpload(image: UIImage, token: Int) async -> String? {
        defer { photoUploadTasks[token] = nil }
        guard let data = await Task.detached(priority: .userInitiated, operation: {
            RecipePhotoEncoder.jpegData(from: image)
        }).value else {
            Self.logger.error("[Recipe] draft.photo encode failed")
            markPhotoFailed(image: image, token: token)
            return nil
        }
        if token == photoPickToken {
            unsentPhoto = data
        }
        do {
            let uploaded = try await imageRepository.upload(jpegData: data)
            sessionUploadedImageIds.append(uploaded.id)
            if token == photoPickToken {
                unsentPhoto = nil
                let seededURL = uploaded.url
                Task.detached(priority: .userInitiated) {
                    FoodImagePipeline.seedCache(image, for: seededURL)
                }
                photo = .uploaded(id: uploaded.id, url: uploaded.url, image: image)
            }
            return uploaded.id
        } catch is CancellationError {
            return nil
        } catch {
            Self.logger
                .error("[Recipe] draft.photo upload failed: \(String(describing: error), privacy: .public)")
            markPhotoFailed(image: image, token: token)
            return nil
        }
    }

    @MainActor
    private func markPhotoFailed(image: UIImage, token: Int) {
        guard token == photoPickToken else { return }
        photo = .failed(image)
    }

    @MainActor
    private func startPhotoCleanup(savedImageURL: String?, uid: String) {
        let savedId = RecipeImageURL.id(from: savedImageURL)
        let ids = sessionUploadedImageIds
        let removedId = savedId == nil ? RecipeImageURL.id(from: editingDish?.imageURL) : nil
        let pending = discardedUploadTasks + photoUploadTasks.values
        sessionUploadedImageIds = []
        discardedUploadTasks = []
        photoUploadTasks = [:]
        photoUploadTask = nil
        startCleanup(keeping: savedId, awaiting: pending, ids: ids, removed: removedId.map { ($0, uid) })
    }

    private func startCleanup(
        keeping savedId: String?,
        awaiting tasks: [Task<String?, Never>],
        ids: [String],
        removed: (id: String, uid: String)? = nil
    ) {
        guard !tasks.isEmpty || !ids.isEmpty || removed != nil else { return }
        let repository = imageRepository
        let recipes = dishRepository
        photoCleanupTask = Task {
            var orphans = ids
            if let removed, await !recipes.isPhotoInUse(id: removed.id, uid: removed.uid) {
                orphans.append(removed.id)
            }
            for task in tasks {
                if let uploadedId = await task.value, !orphans.contains(uploadedId) {
                    orphans.append(uploadedId)
                }
            }
            for id in orphans where id != savedId {
                await repository.delete(id: id)
            }
        }
    }

    private func discardPendingUploads() {
        guard !photoUploadTasks.isEmpty else { return }
        discardedUploadTasks.append(contentsOf: photoUploadTasks.values)
        photoUploadTasks = [:]
    }

    private func photoOutcome(savedImageURL: String?) -> PhotoSaveOutcome? {
        guard photo.isFailed || photo.isUploading else { return nil }
        return savedImageURL == nil ? .dropped : .keptPrevious
    }

    private var resolvedImageURL: String? {
        switch photo {
        case .none: nil
        case .uploaded: photo.uploadedURL
        case .uploading, .failed: previousImageURL
        }
    }

    private static func seededPhoto(from imageURL: String?) -> PhotoState {
        guard let url = imageURL?.trimmedNonEmpty else { return .none }
        return .uploaded(id: RecipeImageURL.id(from: url), url: url, image: nil)
    }

    private static func signature(
        name: String,
        descriptionText: String,
        photo: PhotoState,
        isLiquid: Bool,
        cookedWeightG: Double?,
        rows: [Row]
    ) -> Signature {
        Signature(
            name: name,
            descriptionText: descriptionText,
            photo: photoSignature(of: photo),
            isLiquid: isLiquid,
            cookedWeightG: cookedWeightG,
            rows: rows.map { RowSignature(name: $0.name, brand: $0.brand, gramsText: $0.gramsText) }
        )
    }

    private static func photoSignature(of photo: PhotoState) -> PhotoSignature {
        switch photo {
        case .none: .none
        case let .uploading(image), let .failed(image): .staged(image)
        case let .uploaded(_, url, _): .uploaded(url)
        }
    }

    static func sanitizedGrams(_ text: String) -> String {
        NumericSanitizer.sanitize(text, maxIntDigits: maxGramsDigits, precision: 1)
    }

    static func sanitizedCooked(_ text: String) -> String {
        NumericSanitizer.sanitize(text, maxIntDigits: maxCookedDigits, precision: 1)
    }

    static func weightText(from value: Double) -> String {
        MacroFormat.oneDecimal(value)
    }
}

extension RecipeDraftViewModel: Hashable {

    static func == (lhs: RecipeDraftViewModel, rhs: RecipeDraftViewModel) -> Bool {
        lhs === rhs
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

extension RecipeDraftViewModel.Row {

    init(history ingredient: Ingredient) {
        self.init(
            rowId: UUID(),
            ingredientId: ingredient.id.map { "\(FirestorePaths.ingredientsCollection)/\($0)" },
            name: ingredient.name,
            brand: ingredient.brand,
            gramsText: "",
            per100g: ingredient.per100g,
            isLiquid: ingredient.isLiquid ?? false,
            emoji: ingredient.emoji,
            imageURL: ingredient.imageURL,
            barcode: ingredient.barcode,
            source: ingredient.source
        )
    }

    init(snapshot: DishIngredient) {
        self.init(
            rowId: UUID(),
            ingredientId: snapshot.ingredientId,
            name: snapshot.name,
            brand: snapshot.brand,
            gramsText: RecipeDraftViewModel.weightText(from: snapshot.grams),
            per100g: snapshot.per100g,
            isLiquid: snapshot.isLiquid ?? false,
            emoji: snapshot.emoji,
            imageURL: snapshot.imageURL,
            barcode: nil,
            source: snapshot.source
        )
    }
}
