import XCTest
@testable import FilmShelf

final class ShelfTests: XCTestCase {
    func testOlderShelfLoadsAndCollectionsKeepCatalogEntries() throws {
        let data=Data(#"{"stars":[],"recipes":[]}"#.utf8)
        var shelf=try JSONDecoder().decode(Library.Personal.self,from:data)
        XCTAssertTrue(shelf.collections.isEmpty)
        let recipe=Recipe.starter()
        shelf.recipes=[recipe]
        shelf.collections["Travel"]=[recipe.id,"catalog"]
        shelf.stars=[recipe.id]
        shelf.delete(recipe.id)
        let copy=try JSONDecoder().decode(Library.Personal.self,from:JSONEncoder().encode(shelf))
        XCTAssertEqual(copy.collections["Travel"],["catalog"])
        XCTAssertTrue(copy.stars.isEmpty)
    }

    func testSyncKeepsConflictsAndUnionsIndependentChanges() throws {
        var original=Library.Personal()
        original.recipes=[Recipe(name:"Test")]
        var first=original,second=original
        first.recipes[0].name="Local"
        second.recipes[0].name="Remote"
        first.stars=["sky"];second.stars=["land"]
        first.collections["Trip"]=["one"];second.collections["Trip"]=["two"]
        let merged=try Library.Personal.merge(local:first,remote:second,base:original)
        XCTAssertEqual(merged.collections["Trip"],["one","two"])
        XCTAssertEqual(merged.stars,["sky","land"])
        XCTAssertEqual(merged.recipes.map(\.name),["Local","Remote (conflict copy)"])
        XCTAssertEqual(Set(merged.recipes.map(\.id)).count,2)
        XCTAssertEqual(try Library.Personal.merge(local:merged,remote:merged,base:merged),merged)
    }

    func testRemoteDeletionAndCorruptShelf() throws {
        var shelf=Library.Personal()
        let recipe=Recipe.starter()
        shelf.recipes=[recipe];shelf.stars=[recipe.id]
        var peer=shelf
        peer.delete(recipe.id)
        let result=try Library.Personal.merge(local:shelf,remote:peer,base:shelf)
        XCTAssertTrue(result.recipes.isEmpty)
        XCTAssertTrue(result.stars.isEmpty)
        peer.recipes=[recipe,recipe]
        XCTAssertThrowsError(try Library.Personal.merge(local:shelf,remote:peer,base:shelf))
    }

    @MainActor
    func testWidgetLinksOnlyNavigate() async throws {
        let shelf=Library(file:nil)
        for (route,tab) in [("favorites",1),("camera",2),("suggestions",1),("write",1)] {
            shelf.openShortcut(try XCTUnwrap(URL(string:"filmshelf://"+route)))
            XCTAssertEqual(shelf.tab,tab)
        }
        XCTAssertTrue(shelf.mine.recipes.isEmpty)
        XCTAssertNil(shelf.draft)
        XCTAssertFalse(shelf.canSync)
    }

    func testLightTimeAndWeatherAffectRank() {
        let settings=Conditions(weather:"Rain",lighting:"Hard sun",period:"Now")
        let night=Recipe(name:"Night",values:["Film Simulation":"Acros","Highlight":"-1"])
        let other=Recipe(name:"Sun",values:["Film Simulation":"Provia"])
        let picks=settings.picks([other,night],hour:22)
        XCTAssertEqual(picks.first?.recipe.id,night.id)
        XCTAssertEqual(picks.first?.reasons.count,3)
        XCTAssertEqual(settings.reasons(night,hour:12).count,2)
    }

    func testRefinementCarriesOnlySettingsAndRequest() {
        var original=Recipe.starter()
        original.notes="Personal note"
        let request=Gemini.refine("More contrast",previous:original)
        XCTAssertTrue(request.contains("Film Simulation: Provia"))
        XCTAssertTrue(request.contains("More contrast"))
        XCTAssertFalse(request.contains("Personal note"))
        XCTAssertEqual(Gemini.refine("Start",previous:nil),"Start")
    }
}
