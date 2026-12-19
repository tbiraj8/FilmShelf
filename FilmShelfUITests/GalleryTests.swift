import XCTest

@MainActor
final class GalleryTests: XCTestCase {
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("-FilmShelfUITest")
        app.launch()
        return app
    }

    func testInlinePhotoSelectionAndFullScreen() throws {
        let app = launch()
        let firstRecipe = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Kodachrome 64")).firstMatch
        XCTAssertTrue(firstRecipe.waitForExistence(timeout: 12))
        firstRecipe.tap()
        let second = app.buttons["gallery.preview.2"]
        XCTAssertTrue(second.waitForExistence(timeout: 8))
        second.tap()
        let position = app.staticTexts["gallery.position"]
        XCTAssertTrue(position.wait(for: \.label, toEqual: "Fuji X Weekly  ·  Photo 2 of 30", timeout: 5))
        XCTAssertFalse(app.buttons["Done"].exists)
        let expand = app.buttons["gallery.expand"]
        XCTAssertTrue(expand.isHittable)
        expand.tap()
        XCTAssertTrue(app.staticTexts["2 / 30"].waitForExistence(timeout: 6))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["3 / 30"].waitForExistence(timeout: 6))
        app.buttons["Done"].tap()
        XCTAssertTrue(position.wait(for: \.label, toEqual: "Fuji X Weekly  ·  Photo 3 of 30", timeout: 5))
        XCTAssertTrue(app.buttons["gallery.preview.3"].isSelected)
        app.buttons["gallery.preview.1"].tap()
        XCTAssertTrue(position.wait(for: \.label, toEqual: "Fuji X Weekly  ·  Photo 1 of 30", timeout: 5))
        XCTAssertTrue(app.buttons["Share recipe settings"].exists)
    }

    func testEditorAndImportSheets() {
        let app = launch()
        let shelf = app.tabBars.buttons["My shelf"]
        XCTAssertTrue(shelf.waitForExistence(timeout:10))
        shelf.tap()
        app.buttons["New recipe"].tap()
        XCTAssertTrue(app.navigationBars["Recipe editor"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        app.buttons["Cancel"].tap()
        app.buttons["Discard"].tap()
        app.buttons["Import"].tap()
        XCTAssertTrue(app.buttons["Find settings"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["Find settings"].isEnabled)
        app.buttons["Close"].tap()
    }

    func testGeminiPreviewWithoutNetwork() {
        let app=launch()
        let tab=app.tabBars.buttons["Gemini"]
        XCTAssertTrue(tab.waitForExistence(timeout:10))
        tab.tap()
        for name in ["ChatGPT", "Claude"] { XCTAssertFalse(app.buttons["Copy & open \(name)"].isEnabled) }
        app.buttons["Golden hour"].tap()
        for name in ["Gemini","ChatGPT","Claude"] { XCTAssertTrue(app.buttons["Copy & open \(name)"].isEnabled) }
        if !app.buttons["Paste Gemini JSON"].isHittable { app.swipeUp() }
        XCTAssertTrue(app.buttons["Copy prompt"].isEnabled)
        app.buttons["Paste Gemini JSON"].tap()
        app.swipeUp()
        app.buttons["Load example JSON"].tap()
        app.buttons["Preview JSON"].tap()
        XCTAssertTrue(app.staticTexts["Late Afternoon"].waitForExistence(timeout:6))
        app.buttons["Review and save"].tap()
        XCTAssertTrue(app.navigationBars["Recipe editor"].waitForExistence(timeout:6))
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS 'Late Afternoon'")).firstMatch.waitForExistence(timeout:6))
    }

    func testScreenshotRecognition() {
        let app=launch()
        let tab=app.tabBars.buttons["Gemini"]
        XCTAssertTrue(tab.waitForExistence(timeout:10))
        tab.tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["Paste image"].exists)
        if !app.buttons["Test screenshot"].isHittable { app.swipeUp() }
        app.buttons["Test screenshot"].tap()
        if !app.buttons["Review detected settings"].isHittable { app.swipeUp() }
        let review=app.buttons["Review detected settings"]
        XCTAssertTrue(review.waitForExistence(timeout:20))
        review.tap()
        XCTAssertTrue(app.navigationBars["Recipe editor"].waitForExistence(timeout:6))
        XCTAssertEqual(app.textFields["editor.name"].value as? String,"Sample Film")
        let simulation=app.descendants(matching:.any)["editor.field.Film Simulation"].firstMatch
        XCTAssertTrue(simulation.waitForExistence(timeout:4))
        XCTAssertEqual(simulation.value as? String,"Classic Chrome")
    }

    func testRecipeToolsAndCameraRemainReadOnlyOnOpen() {
        let app = launch()
        let tools = app.buttons["Recipe tools"]
        XCTAssertTrue(tools.waitForExistence(timeout: 12))
        tools.tap()
        let suggestions = app.buttons["What to shoot"]
        XCTAssertTrue(suggestions.waitForExistence(timeout: 6))
        suggestions.tap()
        XCTAssertTrue(app.navigationBars["What to shoot"].waitForExistence(timeout: 6))
        app.tabBars.buttons["Camera"].tap()
        let read = app.buttons["Read & back up C1–C7"]
        XCTAssertTrue(read.waitForExistence(timeout: 6))
        XCTAssertFalse(read.isEnabled)
    }

    func testCompareAndCollect() {
        let app=launch()
        let row=app.buttons.matching(NSPredicate(format:"label CONTAINS 'Kodachrome 64'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout:12))
        row.tap()
        let compare=app.buttons["Compare recipes"]
        XCTAssertTrue(compare.waitForExistence(timeout:6))
        compare.tap()
        XCTAssertTrue(app.buttons["Choose 2"].waitForExistence(timeout:6))
        app.buttons["Done"].tap()
        app.buttons["Collections"].tap()
        let field=app.textFields["New collection"]
        XCTAssertTrue(field.waitForExistence(timeout:5))
        field.tap()
        field.typeText("Trips")
        app.buttons["Create"].tap()
        XCTAssertTrue(app.switches["Trips"].firstMatch.waitForExistence(timeout:5))
        app.buttons["Done"].tap()
    }

    func testSearchFilterAndClear() {
        let app = launch()
        let field = app.textFields["shelf.search"]
        XCTAssertTrue(field.waitForExistence(timeout:10))
        field.tap()
        field.typeText("portra dr400\n")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS[c] 'Portra'")).firstMatch.waitForExistence(timeout:5))
        app.buttons["Clear filters"].tap()
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.staticTexts["No matches"].waitForExistence(timeout:4))
        app.buttons["Clear filters"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS 'Kodachrome 64'")).firstMatch.waitForExistence(timeout:5))
    }

    func testImportAndSaveDraft() {
        let app = launch()
        let shelf = app.tabBars.buttons["My shelf"]
        XCTAssertTrue(shelf.waitForExistence(timeout:10))
        shelf.tap()
        app.buttons["Import"].tap()
        let field=app.descendants(matching:.any)["import.input"]
        XCTAssertTrue(field.waitForExistence(timeout:6))
        field.tap()
        field.typeText("Name: Morning\nClassic Chrome\nHighlight: -1")
        app.buttons["Find settings"].tap()
        XCTAssertTrue(app.navigationBars["Recipe editor"].waitForExistence(timeout:6))
        app.buttons["Save"].tap()
        let saved=app.buttons.matching(NSPredicate(format:"label CONTAINS 'Morning'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout:6))
        saved.tap()
        XCTAssertTrue(app.buttons["Edit recipe"].waitForExistence(timeout:6))
    }
}
