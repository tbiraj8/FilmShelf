import XCTest
@testable import FilmShelf

final class PhotoRecipeTests:XCTestCase {
    func testJPEGDirectoriesAndTruncation() throws {
        var note=Data("FUJIFILM".utf8)
        note.append(.long(12))
        note.append(.word(2))
        for (key,type,value) in [(0x1401,3,0x600),(0x1040,9,-8)] {
            note.append(.word(key));note.append(.word(type))
            note.append(.long(1));note.append(.long(value))
        }
        note.append(.long(0))
        var tiff=Data([73,73,42,0,8,0,0,0])
        for (key,type,count,value) in [(0x8769,4,1,26),(0x927c,7,note.count,44)] {
            tiff.append(.word(1));tiff.append(.word(key));tiff.append(.word(type))
            tiff.append(.long(count));tiff.append(.long(value));tiff.append(.long(0))
        }
        let app1=Data("Exif\0\0".utf8)+tiff+note
        let jpeg=Data([0xff,0xd8,0xff,0xe1,0,UInt8(app1.count+2)])+app1
        let result=try PhotoRecipe.extract(jpeg)
        XCTAssertEqual(result.simulation,"Classic Chrome")
        XCTAssertEqual(result.values["Shadow"],"0.5")
        XCTAssertNil(result.values["Color"])
        for count in 0..<jpeg.count {XCTAssertThrowsError(try PhotoRecipe.extract(jpeg.prefix(count)))}
    }

    func testMakerNoteOverridesColorForAcros() throws {
        let r=try PhotoRecipe.decode([0x1401:0,0x1003:0x501,0x100a:40,0x1100a:-80,
                                     0x1047:32,0x104c:16,0x100e:0x2e0],model:"X100VI")
        XCTAssertEqual(r.simulation,"Acros+R")
        XCTAssertEqual(r.values["WB Shift"],"R2 B-4")
        XCTAssertEqual(r.values["Grain Effect"],"Weak, Small")
        XCTAssertEqual(r.values["Noise Reduction"],"-4")
        XCTAssertThrowsError(try PhotoRecipe.decode([:],model:"Unknown"))
    }
}
