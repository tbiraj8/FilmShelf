import XCTest
@testable import FilmShelf

final class CameraTests: XCTestCase {
    private func deviceInfo(model: String = "X100VI") -> Data {
        var data = Data(repeating: 0, count: 8)
        data.append(.ptpString("Fixture"))
        data.append(Data(repeating: 0, count: 22))
        for text in ["FUJIFILM", model, "1.0", "mock"] { data.append(.ptpString(text)) }
        return data
    }

    @MainActor
    func testSevenBankBackupAndRestorePreview() async throws {
        var recipe=Recipe.starter()
        recipe.name="Rain"
        recipe.values["White Balance"]="5200K"
        recipe.values["WB Shift"]="R+2 B-4"
        recipe.values["Shadow"]="-0.5"
        let bank=Plan(recipe).writes
        var selected=3
        let info=deviceInfo()
        let session=BankSession { op,property,payload in
            if op==0x1001 {return info}
            if property==0xD18C {
                if let payload {selected=try payload.number()}
                return .word(selected)
            }
            XCTAssertNil(payload)
            return try XCTUnwrap(bank[try XCTUnwrap(property)])
        }
        let copy=try await session.snapshotAll()
        XCTAssertEqual(selected,3)
        XCTAssertEqual(copy.slots.map(\.slot),Array(1...7))
        let saved=try JSONDecoder().decode(CameraBackup.self,from:JSONEncoder().encode(copy))
        XCTAssertEqual(try saved.slots[3].restorePlan().writes,bank)
        XCTAssertThrowsError(try CameraBackup(Array(copy.slots.dropLast())))
        let invalid=FilmShelf.Preview(info:copy.slots[0].info,slot:1,original:[:],proposed:[:])
        XCTAssertThrowsError(try invalid.restorePlan())
    }

    func testRejectsUnsupportedAndTruncatedCameraInfo() {
        XCTAssertThrowsError(try CameraInfo(deviceInfo(model: "Other")))
        XCTAssertThrowsError(try CameraInfo(deviceInfo().dropLast()))
    }

    @MainActor
    func testImportSaveReloadAndTransferToSimulatedBank() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let json = #"{"name":"Rain","filmSimulation":"Classic Chrome","wbBlue":-3,"shadow":0.5}"#
        let draft = try Gemini.draft(json)
        XCTAssertTrue(Library(file: file).save(draft.recipe))
        let saved = try XCTUnwrap(Library(file: file).mine.recipes.first)
        let plan = Plan(saved)

        let info = deviceInfo()
        var slot = 1
        var bank = Dictionary(uniqueKeysWithValues: Plan.order.map { ($0, Data.word(0)) })
        bank[0xD18D] = .ptpString("Before")
        let original = bank
        var backup: FilmShelf.Preview?
        let session = BankSession { op, property, payload in
            if op == 0x1001 { return info }
            let code = try XCTUnwrap(property)
            if code == 0xD18C {
                if let payload { slot = try payload.number() }
                return .word(slot)
            }
            XCTAssertEqual(slot, 4)
            if let payload {
                XCTAssertEqual(op, 0x1016)
                XCTAssertEqual(backup?.original, original, "Backup must precede every setting write")
                bank[code] = payload
                return Data()
            }
            XCTAssertEqual(op, 0x1015)
            return try XCTUnwrap(bank[code])
        }
        let preview = try await session.run(slot: 4, plan: plan) { _ in XCTFail("Preview backed up") }
        XCTAssertEqual(bank, original)
        XCTAssertEqual(slot, 1)
        XCTAssertEqual(preview.slotName, "Before")
        _ = try await session.run(slot: 4, plan: plan, expected: preview) { backup = $0 }
        XCTAssertEqual(backup, preview)
        XCTAssertEqual(slot, 1)
        XCTAssertEqual(try bank[0xD18D]?.name(), "Rain")
        XCTAssertEqual(bank[0xD192], .word(11))
        XCTAssertEqual(bank[0xD19B], .word(-3))
        XCTAssertEqual(bank[0xD19E], .word(5))
        let readback = try await session.run(slot: 4, plan: plan) { _ in XCTFail("Unexpected backup") }
        XCTAssertTrue(readback.differences.isEmpty)
        XCTAssertEqual(slot, 1)
    }

    func testKelvinShiftsAndHalfStopsUseSignedLittleEndianValues() {
        var recipe = Recipe.starter()
        recipe.values["White Balance"] = "5200K"
        recipe.values["WB Shift"] = "R+2 B-4"
        recipe.values["Highlight"] = "-0.5"
        let plan = Plan(recipe)
        XCTAssertTrue(plan.issues.isEmpty)
        XCTAssertEqual(plan.writes[0xD199], Data([0x07, 0x80]))
        XCTAssertEqual(plan.writes[0xD19C], Data([0x50, 0x14]))
        XCTAssertEqual(plan.writes[0xD19A], Data([2, 0]))
        XCTAssertEqual(plan.writes[0xD19B], Data([0xfc, 0xff]))
        XCTAssertEqual(plan.writes[0xD19D], Data([0xfb, 0xff]))
    }

    func testMonochromeSkipsColorWrites() {
        var recipe = Recipe.starter()
        recipe.values["Film Simulation"] = "Acros+R"
        recipe.values["Color"] = "2"
        let plan = Plan(recipe)
        XCTAssertTrue(plan.issues.isEmpty)
        XCTAssertNil(plan.writes[0xD19F])
        XCTAssertNil(plan.writes[0xD196])
        XCTAssertNil(plan.writes[0xD197])
        XCTAssertTrue(plan.manual.contains("Color · 2"))
    }

    func testPreviewReappliesDependentSettingsAndSkipsEquivalentGrain() throws {
        let original: [Int: Data] = [
            0xD191: .word(2), 0xD190: .word(200), 0xD19D: .word(0),
            0xD199: .word(2), 0xD19A: .word(-1), 0xD195: .word(7)
        ]
        var proposed = original
        proposed[0xD191] = .word(0)
        proposed[0xD199] = .word(4)
        proposed[0xD195] = .word(1)
        let preview = Preview(info: try CameraInfo(deviceInfo()), slot: 3, original: original, proposed: proposed)
        XCTAssertEqual(preview.differences, [0xD191, 0xD190, 0xD199, 0xD19A, 0xD19D])
    }

    @MainActor
    func testConflictingRangePriorityStopsBeforeUSB() async {
        var recipe = Recipe.starter()
        recipe.values["D Range Priority"] = "Strong"
        let session = BankSession { _, _, _ in
            XCTFail("Invalid plan reached USB")
            return Data()
        }
        do {
            _ = try await session.run(slot: 1, plan: Plan(recipe)) { _ in XCTFail("Unexpected backup") }
            XCTFail("Conflicting settings were accepted")
        } catch {
            XCTAssertTrue(error is TransferError)
        }
    }

    @MainActor
    func testFailedSelectionReadbackRestoresPreviousSlot() async {
        var selection = 2
        var attempts: [Int] = []
        let info = deviceInfo()
        let session = BankSession { op, key, payload in
            if op == 0x1001 { return info }
            XCTAssertEqual(key, 0xD18C)
            if let payload {
                selection = try payload.number()
                attempts.append(selection)
                return Data()
            }
            if selection == 5 { return Data() } // First confirmation was truncated.
            return .word(selection)
        }
        do {
            _ = try await session.run(slot: 5, plan: Plan(.starter())) { _ in XCTFail("Unexpected backup") }
            XCTFail("Invalid confirmation was accepted")
        } catch {
            XCTAssertTrue(error is TransferError)
        }
        XCTAssertEqual(attempts, [5, 2])
        XCTAssertEqual(selection, 2)
    }
}
