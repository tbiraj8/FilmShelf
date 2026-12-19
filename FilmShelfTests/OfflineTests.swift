#if os(iOS)
import UIKit
import XCTest
@testable import FilmShelf

final class OfflineTests:XCTestCase {
    func testDriveExchangePreservesUnreadableFile() throws {
        let folder=URL.temporaryDirectory.appending(path:UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:folder)}
        let previous=folder.appending(path:"previous.json")
        let shared=folder.appending(path:"FilmShelf-sync-v1.json")
        var shelf=Library.Personal()
        shelf.recipes=[Recipe(name:"Test")]
        let exported=try DriveSync.reconcile(folder:folder,local:shelf,previous:previous)
        XCTAssertEqual(exported,shelf)
        let imported=try DriveSync.reconcile(folder:folder,local:Library.Personal(),previous:previous)
        XCTAssertEqual(imported,shelf)
        let broken=Data("{".utf8)
        try broken.write(to:shared)
        XCTAssertThrowsError(try DriveSync.reconcile(folder:folder,local:shelf,previous:previous))
        XCTAssertEqual(try Data(contentsOf:shared),broken)
    }

    @MainActor
    func testDiskGallerySurvivesRelaunchRejectsBadDataAndRemovesPhotos() async throws {
        let folder=URL.temporaryDirectory.appending(path:UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:folder)}
        let link="https://example.org/sample.jpeg"
        let recipe=Recipe(photos:[link])
        let store=OfflineStore(folder:folder)
        let temporary=folder.appending(path:"download")
        try Data("error page".utf8).write(to:temporary)
        XCTAssertThrowsError(try store.storeDownload(temporary,for:link))
        XCTAssertNil(store.local(link))
        let fixture=UIGraphicsImageRenderer(size:CGSize(width:16,height:16)).jpegData(withCompressionQuality:0.8){context in
            UIColor.orange.setFill()
            context.fill(CGRect(x:0,y:0,width:16,height:16))
        }
        try fixture.write(to:temporary)
        try store.storeDownload(temporary,for:link)
        let restored=OfflineStore(folder:folder)
        XCTAssertEqual(restored.count(recipe),1)
        XCTAssertEqual(try Data(contentsOf:XCTUnwrap(restored.local(link))),fixture)
        restored.remove(recipe)
        XCTAssertNil(OfflineStore(folder:folder).local(link))
    }
}
#endif
