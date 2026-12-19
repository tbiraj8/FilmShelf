import XCTest

@MainActor
final class RecipeFlowTests: XCTestCase {
    func testCreateEditAndDeleteAcrossLaunches() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("-FilmShelfUITest")
        app.launchEnvironment["FILMSHELF_TEST_RUN"] = UUID().uuidString
        let title = "Evening Walk"
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        let empty = app.staticTexts["Your shelf is empty"]
        let name = app.descendants(matching: .any)["editor.name"].firstMatch
        let simulation = app.descendants(matching: .any)["editor.field.Film Simulation"].firstMatch

        func launchShelf() {
            app.launch()
            let shelf = app.tabBars.buttons["My shelf"]
            XCTAssertTrue(shelf.waitForExistence(timeout: 12))
            shelf.tap()
        }

        func chooseSimulation(_ value: String) {
            app.buttons["Choose Film Simulation"].tap()
            let option = app.buttons[value]
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            option.tap()
            XCTAssertEqual(simulation.value as? String, value)
            app.buttons["Save"].tap()
        }

        func reopen(_ expected: String) {
            app.terminate()
            launchShelf()
            XCTAssertTrue(row.waitForExistence(timeout: 6))
            XCTAssertTrue(row.label.contains(expected), row.label)
            row.tap()
            let edit = app.buttons["Edit recipe"]
            XCTAssertTrue(edit.waitForExistence(timeout: 5))
            edit.tap()
            XCTAssertTrue(name.waitForExistence(timeout: 5))
            XCTAssertEqual(name.value as? String, title)
            XCTAssertEqual(simulation.value as? String, expected)
        }

        launchShelf()
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        app.buttons["New recipe"].tap()
        XCTAssertTrue(app.navigationBars["Recipe editor"].waitForExistence(timeout: 8))
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(simulation.value as? String, "Provia")
        name.tap()
        name.typeText(title + "\n")
        chooseSimulation("Classic Chrome")
        XCTAssertTrue(row.waitForExistence(timeout: 6))

        reopen("Classic Chrome")
        chooseSimulation("Velvia")
        XCTAssertTrue(app.buttons["Edit recipe"].waitForExistence(timeout: 5))

        reopen("Velvia")
        app.buttons["Cancel"].tap()
        app.buttons["Discard"].tap()
        let delete = app.buttons["Delete recipe"]
        for _ in 0..<6 {
            if delete.exists && delete.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(delete.isHittable)
        delete.tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 6))
        app.terminate()
        launchShelf()
        XCTAssertTrue(empty.waitForExistence(timeout: 6))
        XCTAssertFalse(row.exists)
    }
}
