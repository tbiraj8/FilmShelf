import XCTest
@testable import FilmShelf

final class LibraryTests: XCTestCase {
    @MainActor
    func testEditsReplaceTheOriginalAndKeepItsFavorite() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let shelf = Library(file: file)
        var recipe = Recipe.starter()
        recipe.name = "Overcast"
        XCTAssertTrue(shelf.save(recipe))
        shelf.star(recipe.id)
        recipe.values["Dynamic Range"] = "DR400"
        XCTAssertTrue(shelf.save(recipe))

        let restored = Library(file: file)
        XCTAssertNil(restored.problem)
        XCTAssertEqual(restored.mine.recipes, [recipe])
        XCTAssertEqual(restored.mine.stars, [recipe.id])
        restored.star(recipe.id)
        XCTAssertTrue(Library(file: file).mine.stars.isEmpty)
    }

    @MainActor
    func testUnreadableShelfCannotBeOverwritten() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let broken = Data("{".utf8)
        try broken.write(to: file)
        let shelf = Library(file: file)
        XCTAssertNotNil(shelf.problem)
        XCTAssertFalse(shelf.save(Recipe.starter()))
        XCTAssertTrue(shelf.mine.recipes.isEmpty)
        XCTAssertEqual(try Data(contentsOf: file), broken)
    }

    @MainActor
    func testFailedWriteDoesNotChangeMemory() async {
        let missing = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let shelf = Library(file: missing.appending(path: "shelf.json"))
        XCTAssertFalse(shelf.save(Recipe.starter()))
        XCTAssertNotNil(shelf.problem)
        XCTAssertTrue(shelf.mine.recipes.isEmpty)
    }
}
