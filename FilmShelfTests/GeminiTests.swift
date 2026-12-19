import XCTest
@testable import FilmShelf

final class GeminiTests: XCTestCase {
    func testChatLinksKeepPromptsLocalAndAttributeReplies() throws {
        for (chat,host) in [(RecipeChat.chatGPT,"chatgpt.com"),(.claude,"claude.ai"),(.gemini,"gemini.google.com")] {
            XCTAssertEqual(chat.url.scheme, "https")
            XCTAssertEqual(chat.url.host,host)
            XCTAssertNil(chat.url.query)
            let result = try Gemini.draft(#"{"name":"Rain","filmSimulation":"Provia"}"#,source:chat)
            XCTAssertEqual(result.recipe.group,chat.rawValue)
        }
    }

    func testPastedDraftListsDefaultsButAPIRequiresCompleteSettings() throws {
        let fence = String(repeating: "\u{60}", count: 3)
        let json = #"{"name":"Snow","filmSimulation":"Acros","wbBlue":-2}"#
        let draft = try Gemini.draft("\(fence)json\n\(json)\n\(fence)")
        XCTAssertEqual(draft.recipe.group, "Gemini")
        XCTAssertEqual(draft.recipe.values["WB Shift"], "R0 B-2")
        XCTAssertTrue(draft.defaults.contains("wbRed"))
        XCTAssertFalse(draft.defaults.contains("wbBlue"))
        XCTAssertThrowsError(try Gemini.draft(json, requireComplete: true))
    }

    func testTextRequestKeepsCredentialInHeaderAndOmitsPhoto() throws {
        let marker = UUID().uuidString
        let request = try Gemini.request("Soft evening light", key: marker)
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), marker)
        XCTAssertEqual(request.url?.scheme, "https")
        XCTAssertEqual(request.url?.host, "generativelanguage.googleapis.com")
        XCTAssertNil(request.url?.query)
        let data = try XCTUnwrap(request.httpBody)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(marker))
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(body["store"] as? Bool, false)
        XCTAssertTrue(try XCTUnwrap(body["input"] as? String).contains("Soft evening light"))
    }

    func testPhotoRequestRequiresNonemptyImageAndEncodesJPEG() throws {
        let marker = UUID().uuidString
        XCTAssertThrowsError(try Gemini.request("", key: marker, image: Data()))
        let jpeg = Data([0xff, 0xd8, 0xff, 0xd9])
        let request = try Gemini.request("", key: marker, image: jpeg)
        let data = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let parts = try XCTUnwrap(body["input"] as? [[String: String]])
        XCTAssertEqual(parts.compactMap { $0["type"] }, ["text", "image"])
        XCTAssertEqual(parts.last?["mime_type"], "image/jpeg")
        XCTAssertEqual(parts.last?["data"], jpeg.base64EncodedString())
        XCTAssertEqual(body["store"] as? Bool, false)
    }

    func testFailedRequestsAndIncompleteRepliesNeverProduceADraft() {
        let data = Data(#"{"status":"in_progress","steps":[]}"#.utf8)
        for (status, reason) in [(200, "completed"), (403, "Access denied"), (429, "quota"), (503, "unavailable")] {
            XCTAssertThrowsError(try Gemini.decode(data, status: status)) { error in
                XCTAssertTrue(error.localizedDescription.contains(reason))
            }
        }
    }
}
