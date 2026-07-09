import XCTest
@testable import Caloriest

@MainActor
final class FoodImagePrefetcherTests: BaseTestCase {

    private func hit(_ imageURL: String?, slug: String) -> FoodSearchHit {
        MockFoodSearchClient.makeHit(slug: slug, name: slug, imageURL: imageURL)
    }

    func test_imageURLs_fromHits_limitLessThanHitCount_returnsOnlyFirstLimitInOrder() throws {
        let hits = [
            hit("https://x.test/1.jpg", slug: "a"),
            hit("https://x.test/2.jpg", slug: "b"),
            hit("https://x.test/3.jpg", slug: "c"),
            hit("https://x.test/4.jpg", slug: "d"),
            hit("https://x.test/5.jpg", slug: "e")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 3)
        let expected = try [
            XCTUnwrap(URL(string: "https://x.test/1.jpg")),
            XCTUnwrap(URL(string: "https://x.test/2.jpg")),
            XCTUnwrap(URL(string: "https://x.test/3.jpg"))
        ]
        XCTAssertEqual(
            result, expected,
            "Task spec §1: 'returns URLs of the FIRST limit hits only' — 5 hits, limit 3 must yield exactly " +
                "hits 1-3 in order. Catches: .suffix instead of .prefix, or ignoring the limit entirely."
        )
    }

    func test_imageURLs_fromHits_limitEqualsHitCount_returnsAllInOrder() throws {
        let hits = [
            hit("https://x.test/1.jpg", slug: "a"),
            hit("https://x.test/2.jpg", slug: "b")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 2)
        XCTAssertEqual(
            result.count, 2,
            "Task spec §1: limit == hit count must return every hit's URL, not an off-by-one-short list."
        )
        XCTAssertEqual(result[0], try XCTUnwrap(URL(string: "https://x.test/1.jpg")))
        XCTAssertEqual(result[1], try XCTUnwrap(URL(string: "https://x.test/2.jpg")))
    }

    func test_imageURLs_fromHits_limitZero_returnsEmpty() {
        let hits = [hit("https://x.test/1.jpg", slug: "a")]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 0)
        XCTAssertTrue(
            result.isEmpty,
            "Task spec §1: limit is the count of leading hits to consider — limit 0 must return no URLs. " +
                "Catches an off-by-one that treats limit 0 as 'no limit' or as limit 1."
        )
    }

    func test_imageURLs_fromHits_limitGreaterThanHitCount_returnsAllAvailable() throws {
        let hits = [
            hit("https://x.test/1.jpg", slug: "a"),
            hit("https://x.test/2.jpg", slug: "b")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 100)
        XCTAssertEqual(
            result.count, 2,
            "Task spec §1: a limit larger than the array must return every available hit, not crash or pad " +
                "with placeholders. Catches an unsafe index/force-unwrap on prefix(limit)."
        )
        XCTAssertEqual(result, try [
            XCTUnwrap(URL(string: "https://x.test/1.jpg")),
            XCTUnwrap(URL(string: "https://x.test/2.jpg"))
        ])
    }

    func test_imageURLs_fromHits_nilImageURL_isDropped() {
        let hits = [hit(nil, slug: "a"), hit("https://x.test/2.jpg", slug: "b")]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 10)
        XCTAssertEqual(
            result.count, 1,
            "Task spec §1: 'empty/nil dropped' — a hit with no imageURL contributes nothing, and must not " +
                "crash or produce a spurious URL."
        )
    }

    func test_imageURLs_fromHits_whitespaceOnlyImageURL_isDropped() {
        let hits = [hit("   ", slug: "a"), hit("https://x.test/2.jpg", slug: "b")]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 10)
        XCTAssertEqual(
            result.count, 1,
            "Task spec §1: 'whitespace-trimmed, empty/nil dropped' — a whitespace-only imageURL trims to " +
                "empty and must be dropped, not parsed into a bogus URL. Catches a missing isEmpty check " +
                "after trimming."
        )
        XCTAssertEqual(result.first, URL(string: "https://x.test/2.jpg"))
    }

    func test_imageURLs_fromHits_trimsSurroundingWhitespace() throws {
        let hits = [hit("  https://x.test/1.jpg  ", slug: "a")]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 10)
        XCTAssertEqual(
            result, try [XCTUnwrap(URL(string: "https://x.test/1.jpg"))],
            "Task spec §1: imageURL is 'whitespace-trimmed' before parsing — the surrounding spaces must not " +
                "survive into the parsed URL. Catches a missing .trimmingCharacters call."
        )
    }

    func test_imageURLs_fromHits_duplicateURLsAcrossHits_areNotDeduplicated() {
        let hits = [
            hit("https://x.test/1.jpg", slug: "a"),
            hit("https://x.test/1.jpg", slug: "b")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: hits, limit: 10)
        XCTAssertEqual(
            result.count, 2,
            "Task spec §1: only the entries-array overload dedupes; the hits/limit overload must preserve a " +
                "URL that repeats across two distinct hits. Catches an over-eager blanket de-dup being applied " +
                "to the hits path too."
        )
    }

    func test_imageURLs_fromHits_emptyHitsArray_returnsEmpty() {
        XCTAssertTrue(
            FoodImagePrefetcher.imageURLs(from: [FoodSearchHit](), limit: 8).isEmpty,
            "Boundary: an empty hits array must yield an empty URL list, not crash on prefix(limit:)."
        )
    }

    func test_imageURLs_fromEntries_dedupesPreservingFirstOccurrenceOrder() throws {
        let entries = [
            DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/b.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/c.jpg")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: entries)
        XCTAssertEqual(
            result, try [
                XCTUnwrap(URL(string: "https://x.test/a.jpg")),
                XCTUnwrap(URL(string: "https://x.test/b.jpg")),
                XCTUnwrap(URL(string: "https://x.test/c.jpg"))
            ],
            "Task spec §1: 'dedupes preserving first-occurrence order' — a URL repeated at position 3 " +
                "collapses into its FIRST occurrence's slot (index 0), not a re-sort or last-occurrence-wins " +
                "ordering. Catches Set-based dedup (loses order) or keeping the later duplicate's position."
        )
    }

    func test_imageURLs_fromEntries_nilImageURL_isDropped() {
        let entries = [DiaryEntry.makeMock(imageURL: nil), DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg")]
        let result = FoodImagePrefetcher.imageURLs(from: entries)
        XCTAssertEqual(
            result.count, 1,
            "Task spec §1: a nil imageURL entry contributes nothing to the warm list."
        )
    }

    func test_imageURLs_fromEntries_whitespaceOnlyImageURL_isDropped() {
        let entries = [DiaryEntry.makeMock(imageURL: "   "), DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg")]
        let result = FoodImagePrefetcher.imageURLs(from: entries)
        XCTAssertEqual(
            result.count, 1,
            "Task spec §1: a whitespace-only imageURL trims to empty and must be dropped, not parsed into a " +
                "bogus URL."
        )
    }

    func test_imageURLs_fromEntries_emptyArray_returnsEmpty() {
        XCTAssertTrue(
            FoodImagePrefetcher.imageURLs(from: [DiaryEntry]()).isEmpty,
            "Boundary: an empty diary-entries array must yield an empty URL list."
        )
    }

    func test_imageURLs_fromEntries_trimsWhitespaceBeforeDedupeAndParse() throws {
        let entries = [
            DiaryEntry.makeMock(imageURL: " https://x.test/a.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg ")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: entries)
        XCTAssertEqual(
            result, try [XCTUnwrap(URL(string: "https://x.test/a.jpg"))],
            "Task spec §1: trimming happens BEFORE the dedupe key is computed — two entries whose raw " +
                "imageURL differs only by surrounding whitespace must collapse into ONE URL. Catches deduping " +
                "on the untrimmed raw string (would keep both as 'different')."
        )
    }

    func test_imageURLs_fromEntries_preservesOrder_noDuplicates() throws {
        let entries = [
            DiaryEntry.makeMock(imageURL: "https://x.test/a.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/b.jpg"),
            DiaryEntry.makeMock(imageURL: "https://x.test/c.jpg")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: entries)
        XCTAssertEqual(
            result, try [
                XCTUnwrap(URL(string: "https://x.test/a.jpg")),
                XCTUnwrap(URL(string: "https://x.test/b.jpg")),
                XCTUnwrap(URL(string: "https://x.test/c.jpg"))
            ],
            "Task spec §1: with no duplicates present, order must exactly mirror the input entries array. " +
                "Catches an accidental reverse or sort."
        )
    }

    func test_imageURLs_fromFoods_emptyArray_returnsEmpty() {
        XCTAssertTrue(
            FoodImagePrefetcher.imageURLs(from: [Food]()).isEmpty,
            "Boundary: an empty foods array must yield an empty URL list, not crash."
        )
    }

    func test_imageURLs_fromFoods_nilImageURL_isDropped() {
        let foods = [Food.makeMock(imageURL: nil), Food.makeMock(imageURL: "https://x.test/a.jpg")]
        let result = FoodImagePrefetcher.imageURLs(from: foods)
        XCTAssertEqual(
            result.count, 1,
            "Task spec: 'nil/empty dropped' — a Food with no imageURL contributes nothing, and must not " +
                "crash or produce a spurious URL."
        )
    }

    func test_imageURLs_fromFoods_whitespaceOnlyImageURL_isDropped() {
        let foods = [Food.makeMock(imageURL: "   "), Food.makeMock(imageURL: "https://x.test/a.jpg")]
        let result = FoodImagePrefetcher.imageURLs(from: foods)
        XCTAssertEqual(
            result.count, 1,
            "Task spec: 'whitespace-trimmed, empty/nil dropped' — a whitespace-only imageURL trims to empty " +
                "and must be dropped, not parsed into a bogus URL. Catches a missing isEmpty check after " +
                "trimming."
        )
        XCTAssertEqual(result.first, URL(string: "https://x.test/a.jpg"))
    }

    func test_imageURLs_fromFoods_trimsSurroundingWhitespace() throws {
        let foods = [Food.makeMock(imageURL: "  https://x.test/a.jpg  ")]
        let result = FoodImagePrefetcher.imageURLs(from: foods)
        XCTAssertEqual(
            result, try [XCTUnwrap(URL(string: "https://x.test/a.jpg"))],
            "Task spec: imageURL is 'whitespace-trimmed' before parsing — surrounding spaces must not survive " +
                "into the parsed URL. Catches a missing .trimmingCharacters call."
        )
    }

    func test_imageURLs_fromFoods_duplicatesDedupedPreservingFirstOccurrenceOrder() throws {
        let foods = [
            Food.makeMock(name: "A", imageURL: "https://x.test/a.jpg"),
            Food.makeMock(name: "B", imageURL: "https://x.test/b.jpg"),
            Food.makeMock(name: "A-dup", imageURL: "https://x.test/a.jpg"),
            Food.makeMock(name: "C", imageURL: "https://x.test/c.jpg")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: foods)
        XCTAssertEqual(
            result, try [
                XCTUnwrap(URL(string: "https://x.test/a.jpg")),
                XCTUnwrap(URL(string: "https://x.test/b.jpg")),
                XCTUnwrap(URL(string: "https://x.test/c.jpg"))
            ],
            "Task spec: 'deduped preserving first-occurrence order' — a URL repeated at position 3 collapses " +
                "into its FIRST occurrence's slot (index 0), not a re-sort or last-occurrence-wins ordering. " +
                "Catches Set-based dedup that loses order, or keeping the later duplicate's position."
        )
    }

    func test_imageURLs_fromFoods_multiFoodOrderPreserved_noDuplicates() throws {
        let foods = [
            Food.makeMock(name: "A", imageURL: "https://x.test/a.jpg"),
            Food.makeMock(name: "B", imageURL: "https://x.test/b.jpg"),
            Food.makeMock(name: "C", imageURL: "https://x.test/c.jpg")
        ]
        let result = FoodImagePrefetcher.imageURLs(from: foods)
        XCTAssertEqual(
            result, try [
                XCTUnwrap(URL(string: "https://x.test/a.jpg")),
                XCTUnwrap(URL(string: "https://x.test/b.jpg")),
                XCTUnwrap(URL(string: "https://x.test/c.jpg"))
            ],
            "Task spec: 'overall order preserved' — with no duplicates present, order must exactly mirror the " +
                "input foods array. Catches an accidental reverse or sort."
        )
    }
}
