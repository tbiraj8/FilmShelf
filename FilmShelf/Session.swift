import Foundation

struct Preview:Codable,Equatable {
    let info:CameraInfo
    let slot:Int
    let original:[Int:Data]
    let proposed:[Int:Data]
    var differences:[Int] {
        Plan.order.filter { key in
            guard let new=proposed[key] else {return false}
            if key==0xD195 && new == .word(1) && (original[key] == .word(6) || original[key] == .word(7)) { return false }
            if (0xD19A...0xD19C).contains(key),let wb=proposed[0xD199],wb != original[0xD199] {return true}
            if [0xD190,0xD19D,0xD19E].contains(key),proposed[0xD191] == .word(0),original[0xD191] != .word(0) {return true}
            return original[key] != new
        }
    }
    var slotName:String { (try? original[0xD18D]?.name()) ?? "" }

    func editableRecipe() throws -> Recipe {
        guard (1...7).contains(slot), Set(original.keys) == Set(Plan.order) else {
            throw TransferError("Incomplete camera slot.")
        }
        var recipe = Recipe(name: slotName.isEmpty ? "C\(slot)" : slotName, group: "Camera")
        for key in Plan.order where key != 0xD18D {
            guard let data = original[key], data.count == 2 else { throw TransferError("Invalid bank value.") }
            let field = Plan.labels[key]!
            var value = Plan.display(key, data)
            switch key {
            case 0xD19A: value = "R\(value) B\(Plan.display(0xD19B,original[0xD19B]!))"
            case 0xD19B,0xD19C: continue
            case 0xD199 where value == "Kelvin": value = Plan.display(0xD19C,original[0xD19C]!) + "K"
            case 0xD190,0xD19D,0xD19E:
                if original[0xD191] != .word(0) { continue }
            case 0xD196,0xD197,0xD19F:
                if recipe.mono { continue }
            default: break
            }
            recipe.values[key == 0xD19A ? "WB Shift" : field] =
                Recipe.options(field).first { $0.lowercased() == value.lowercased() } ?? value
        }
        return recipe
    }

    func restorePlan() throws -> Plan {
        guard !info.serial.isEmpty else { throw TransferError("A camera serial number is required for restore.") }
        var plan = try Plan(editableRecipe())
        guard plan.issues.isEmpty, slotName.utf16.count <= 25 else {
            throw TransferError("This backup contains unsupported settings. Review them manually.")
        }
        plan.writes[0xD18D] = .ptpString(slotName)
        let check = Preview(info:info,slot:slot,original:original,proposed:plan.writes)
        guard check.differences.isEmpty else { throw TransferError("Cannot reproduce these settings exactly.") }
        return plan
    }
}

struct CameraBackup: Codable, Identifiable {
    let id: UUID
    let date: Date
    let slots: [Preview]
    init(_ snapshots: [Preview]) throws {
        guard snapshots.map(\.slot) == Array(1...7), let first = snapshots.first,
              snapshots.allSatisfy({ $0.info == first.info && Set($0.original.keys) == Set(Plan.order) }) else {
            throw TransferError("The camera changed or a slot was missing. Backup canceled.")
        }
        id = UUID()
        date = Date()
        slots = snapshots
    }
}

@MainActor final class BankSession {
    typealias Send = (Int,Int?,Data?) async throws -> Data
    let send:Send
    init(_ send:@escaping Send){self.send=send}
    func read(_ code:Int) async throws -> Data {
        let bytes=try await send(0x1015,code,nil)
        if code==0xD18D { _=try bytes.name() }
        else if bytes.count != 2 {throw TransferError("Unexpected property size. Check USB RAW CONV./BACKUP RESTORE mode.")}
        return bytes
    }
    private func select(_ slot:Int) async throws {
        guard (1...7).contains(slot) else {throw TransferError("Choose C1–C7.")}
        _=try await send(0x1016,0xD18C,.word(slot))
        try await Task.sleep(nanoseconds:100_000_000)
        try await confirm(slot)
    }
    private func confirm(_ slot:Int) async throws {
        guard try await read(0xD18C) == .word(slot) else {throw TransferError("Couldn’t verify C\(slot).")}
    }
    func run(slot:Int,plan:Plan,expected:Preview?=nil,backup:(Preview)throws->Void) async throws ->Preview {
        guard (1...7).contains(slot) else {throw TransferError("Choose C1–C7.")}
        guard plan.issues.isEmpty,plan.writes[0xD192] != nil,Set(plan.writes.keys).isSubset(of:Plan.order) else {throw TransferError("Review recipe settings.")}
        return try await access(slot:slot, writes:plan.writes,expected:expected,backup:backup)
    }
    func snapshot(_ slot:Int) async throws ->Preview {
        guard (1...7).contains(slot) else {throw TransferError("Choose C1–C7.")}
        return try await access(slot:slot,writes:[:],expected:nil) { _ in throw TransferError("Read only.") }
    }
    func snapshotAll() async throws -> CameraBackup {
        var slots = [Preview]()
        for slot in 1...7 { slots.append(try await snapshot(slot)) }
        return try CameraBackup(slots)
    }
    private func access(slot:Int,writes:[Int:Data],expected:Preview?,backup:(Preview)throws->Void) async throws ->Preview {
        let info=try CameraInfo(await send(0x1001,nil,nil))
        let old=try await read(0xD18C).number()
        guard (1...7).contains(old) else {throw TransferError("Select an initialized C1–C7 photo bank first.")}
        do {
            // The camera may switch slots even if the confirmation read fails.
            try await select(slot)
            var original=[Int:Data]()
            for k in Plan.order { original[k]=try await read(k) }
            try await confirm(slot)
            let review=Preview(info:info,slot:slot,original:original,proposed:writes)
            if let expected {
                guard expected==review else {throw TransferError("The camera or slot changed. Review again.")}
                try backup(review)
                for k in review.differences {
                    try await confirm(slot)
                    guard let value=writes[k] else {throw TransferError("Missing value.")}
                    _=try await send(0x1016,k,value)
                    try await verify(k,value)
                }
                try await confirm(slot)
                for k in Plan.order {
                    if let target=writes[k] { try await verify(k,target) }
                }
                try await confirm(slot)
            }
            if old != slot && (1...7).contains(old) {try await select(old)}
            return review
        } catch {
            if old != slot && (1...7).contains(old) {try? await select(old)}
            throw error
        }
    }
    private func verify(_ k:Int,_ wanted:Data) async throws {
        let actual=try await read(k)
        if k==0xD195 && wanted == .word(1) && [Data.word(6),Data.word(7)].contains(actual) {return}
        guard actual==wanted else {throw TransferError("Couldn’t verify \(Plan.labels[k] ?? "setting"). Check the slot on your camera.")}
    }
}

struct PTP {
    static func packet(_ op:Int,_ property:Int?,_ sequence:Int)->Data {
        var data=Data.long(property==nil ? 12:16)
        data.append(.word(1));data.append(.word(op));data.append(.long(sequence))
        if let property {data.append(.long(property))}
        return data
    }
    static func check(_ response:Data,_ prop:Int?)throws {
        guard response.count>=12,try response.number()==response.count,try response.number(2)==0,try response.number(4)==3 else {throw TransferError("Invalid response from camera.")}
        let status=try response.number(6)
        guard status==0x2001 else {
            let field=prop.flatMap{Plan.labels[$0]} ?? "USB operation"
            throw TransferError("\(field) rejected (\(String(status,radix:16))). Check USB mode, ISO and drive settings.")
        }
    }
}
