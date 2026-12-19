import XCTest
@testable import FilmShelf

final class RecipeTests: XCTestCase {
    func testPartialJSONKeepsStarterSettings() throws {
        let text = #"{"name":"  Street  ","wbBlue":-4,"color":2}"#
        let recipe = try XCTUnwrap(Exchange.parse(text)?.first)
        var expected = Recipe.starter().values
        expected["WB Shift"] = "R0 B-4"
        expected["Color"] = "2"
        XCTAssertEqual(recipe.name, "Street")
        XCTAssertEqual(recipe.values, expected)
    }

    func testCSVPreservesQuotedFieldsAndMultilineNotes() throws {
        let csv = "name,grainEffect,notes,shadow\r\n\"City, Night\",\"Weak, Large\",\"Use \"\"blue\"\"\r\nhour\",-0.5"
        let recipe = try XCTUnwrap(Exchange.parse(csv)?.first)
        XCTAssertEqual(recipe.name, "City, Night")
        XCTAssertEqual(recipe.values["Grain Effect"], "Weak, Large")
        XCTAssertEqual(recipe.notes, "Use \"blue\"\nhour")
        XCTAssertEqual(recipe.values["Shadow"], "-0.5")
    }

    func testInvalidSecondRecipeRejectsEntireBatch() {
        for field in [#""color":true"#, #""shadow":0.25"#, #""wbBlue":10"#,
                      #""unknown":0"#, #""source":"file:///example""#] {
            let json = #"[{"name":"First"},{"name":"Second",\#(field)}]"#
            XCTAssertThrowsError(try Exchange.parse(json)) { error in
                XCTAssertTrue(error.localizedDescription.contains("Recipe 2"), field)
            }
        }
    }

    func testCSVRejectsDuplicateHeadersAndTruncatedRows() {
        for csv in ["name,color,color\nA,1,2", "name,color\nA", "name,notes\nA,\"unclosed"] {
            XCTAssertThrowsError(try Exchange.parse(csv), csv)
        }
    }

    func testPastedUnicodeMinusSignsSurviveSharing() throws {
        let text = "Name: Sunset\nClassic Chrome\nHighlight: –1\nShadow: −0.5\nHigh ISO NR: −4"
        let recipe = try XCTUnwrap(RecipeImport.parse(text).first)
        XCTAssertEqual(recipe.values["Highlight"], "-1")
        XCTAssertEqual(recipe.values["Shadow"], "-0.5")
        XCTAssertEqual(recipe.values["Noise Reduction"], "-4")
        let copy = try XCTUnwrap(RecipeImport.parse(recipe.shareText).first)
        XCTAssertEqual(copy.name, recipe.name)
        XCTAssertEqual(copy.values, recipe.values)
    }

    func testCustomizingACatalogRecipeKeepsTheOriginal() {
        let original = Recipe(name: "Fog", group: "Catalog", values: ["Film Simulation": "Acros+R"])
        var copy = original.copyForEditing()
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy.group, "My recipe")
        XCTAssertTrue(copy.mono)
        XCTAssertEqual(copy.family, "Acros")
        copy.values["Film Simulation"] = "Velvia"
        copy.notes = "sunny day"
        XCTAssertTrue(copy.matches("fog SUNNY velvia"))
        XCTAssertFalse(copy.matches("fog acros"))
        XCTAssertEqual(original.simulation, "Acros+R")
    }
}
