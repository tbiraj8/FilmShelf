import Foundation

struct TransferError: LocalizedError {
    let errorDescription:String?
    init(_ message:String) { errorDescription=message }
}

extension Data {
    static func word(_ v:Int)->Data {
        let u=UInt16(truncatingIfNeeded:v)
        return Data([UInt8(u & 255),UInt8(u >> 8)])
    }
    static func long(_ v:Int)->Data { word(v) + word(v >> 16) }
    func number(_ pos:Int=0) throws -> Int {
        guard pos>=0,pos+2<=count else {throw TransferError("Incomplete camera response.")}
        return Int(self[pos]) | Int(self[pos+1]) << 8
    }
    static func ptpString(_ text:String)->Data {
        var bytes=Data([UInt8(text.utf16.count+1)])
        for char in text.utf16 {bytes.append(word(Int(char)))}
        bytes.append(word(0))
        return bytes
    }
    func name() throws -> String {
        guard let length=first,count==1+Int(length)*2 else {throw TransferError("Unexpected camera string.")}
        if length==0 { return "" }
        guard suffix(2)==Data.word(0),let s=String(data:dropFirst().dropLast(2),encoding:.utf16LittleEndian) else {throw TransferError("Invalid camera name.")}
        return s
    }
}

struct CameraInfo: Codable, Equatable {
    let model:String
    let firmware:String
    let serial:String
    init(_ bytes:Data) throws {
        var i=8
        func string() throws -> String {
            guard i<bytes.count else {throw TransferError("Missing camera information.")}
            let end=i+1+Int(bytes[i])*2
            guard end<=bytes.count else {throw TransferError("Truncated camera details.")}
            defer { i=end }
            return try bytes.subdata(in:i..<end).name()
        }
        _ = try string()
        i+=2
        for _ in 0..<5 {
            let size=try bytes.number(i)
            guard try bytes.number(i+2)==0 else {throw TransferError("Invalid camera details.")}
            i+=4+2*size
        }
        let brand=try string()
        model=try string()
        firmware=try string()
        serial=try string()
        guard brand.uppercased().contains("FUJIFILM"),["X100VI","FUJIFILM X100VI"].contains(model.uppercased()),!firmware.isEmpty else {throw TransferError("Only FUJIFILM X100VI is supported.")}
    }
}

// Bank values only. See the protocol references in README.md.
struct Plan {
    static let labels=[0xD18D:"Slot name",0xD190:"Dynamic Range",0xD191:"D Range Priority",0xD192:"Film Simulation",0xD195:"Grain Effect",0xD196:"Color Chrome Effect",0xD197:"Color Chrome FX Blue",0xD199:"White Balance",0xD19A:"WB Red",0xD19B:"WB Blue",0xD19C:"Kelvin",0xD19D:"Highlight",0xD19E:"Shadow",0xD19F:"Color",0xD1A0:"Sharpness",0xD1A1:"Noise Reduction",0xD1A2:"Clarity"]
    static let order=[0xD191,0xD190,0xD192,0xD195,0xD196,0xD197,0xD199,0xD19C,0xD19A,0xD19B,0xD19D,0xD19E,0xD19F,0xD1A0,0xD1A1,0xD1A2,0xD18D]
    static let sims=["Provia","Velvia","Astia","PRO Neg. Hi","PRO Neg. Std","Monochrome","Monochrome+Y","Monochrome+R","Monochrome+G","Sepia","Classic Chrome","Acros","Acros+Y","Acros+R","Acros+G","Eterna","Classic Negative","Eterna Bleach Bypass","Nostalgic Neg.","Reala Ace"]
    static let nr=[0x8000,0x7000,0x4000,0x3000,0x2000,0x1000,0,0x6000,0x5000]
    static let wb=["auto":2,"daylight":4,"incandescent":6,"underwater":8,"fluorescent 1":0x8001,"fluorescent 2":0x8002,"fluorescent 3":0x8003,"shade":0x8006,"auto white priority":0x8020,"auto ambience priority":0x8021]
    static let grain=["off","weak, small","strong, small","weak, large","strong, large"]
    static let strengths=["off","weak","strong"]
    static let priority=["off":0,"weak":1,"strong":2,"auto":0x8000]
    var writes=[Int:Data]()
    var manual=[String]()
    var issues=[String]()
    init(_ r:Recipe) {
        let v=r.values.mapValues{$0.lowercased().replacingOccurrences(of:"−",with:"-").replacingOccurrences(of:"–",with:"-").trimmingCharacters(in:.whitespacesAndNewlines)}
        if r.second != nil {issues.append("Multiple exposures require manual setup.")}
        var sim=v["Film Simulation"] ?? ""
        if ["classic neg","classic neg."].contains(sim) {sim="classic negative"}
        if let idx=Self.sims.firstIndex(where:{$0.lowercased()==sim}) {writes[0xD192] = .word(idx+1)}
        else {issues.append("Select a single film simulation.")}
        let mono=sim.hasPrefix("acros") || sim.hasPrefix("monochrome") || sim=="sepia"
        for key in ["ISO","Exposure Compensation","Image Quality","Aspect Ratio","Toning"] {
            if let value=r.values[key] {manual.append(key+" · "+value)}
        }
        let cameraName=String(r.name.folding(options:.diacriticInsensitive,locale:.current).replacingOccurrences(of:"’",with:"'").unicodeScalars.filter{(32...126).contains($0.value)}.prefix(25).map{Character($0)})
        if !cameraName.trimmingCharacters(in:.whitespaces).isEmpty {writes[0xD18D] = .ptpString(cameraName)}
        let hasTones=["Highlight","Shadow","Dynamic Range"].contains{v[$0] != nil}
        if let p=v["D Range Priority"] ?? (hasTones ? "off" : nil) {
            if let n=Self.priority[p],n==0 || !hasTones { writes[0xD191] = .word(n) }
            else {issues.append("Set D Range Priority to Off to set dynamic range or tones.")}
        }
        if let dr=v["Dynamic Range"] {
            let key=dr.replacingOccurrences(of:"dr",with:"").replacingOccurrences(of:"-auto",with:"auto")
            if let n=["100":100,"200":200,"400":400,"auto":65535][key] { writes[0xD190] = .word(n) }
            else { issues.append("Select a dynamic range from the menu.") }
        }
        for code in [0xD195,0xD196,0xD197] {
            let label=Self.labels[code]!
            guard let s=v[label] else {continue}
            if mono && code != 0xD195 {manual.append(label+" · "+s);continue}
            if let i=(code==0xD195 ? Self.grain : Self.strengths).firstIndex(of:s) { writes[code] = .word(i+1) }
            else { issues.append("Choose \(label) from the menu.") }
        }
        var shift=v["WB Shift"]
        if let white=v["White Balance"] {
            let parts=white.components(separatedBy:",")
            let mode=parts[0].trimmingCharacters(in:.whitespaces)
            if let n=Self.wb[mode] { writes[0xD199] = .word(n) }
            else if mode.hasSuffix("k"),let k=Int(mode.dropLast().trimmingCharacters(in:.whitespaces)),(2500...10000).contains(k) {
                writes[0xD199] = .word(0x8007); writes[0xD19C] = .word(k)
            } else {issues.append("Choose White Balance or type a Kelvin value like 5200K.")}
            if parts.count>1 {
                if shift != nil {issues.append("Remove the duplicate shift from White Balance or WB Shift.")}
                shift=parts.dropFirst().joined(separator:",")
            }
        }
        if let shift {
            let s=shift.replacingOccurrences(of:" ",with:"").replacingOccurrences(of:"red",with:"r").replacingOccurrences(of:"blue",with:"b")
            let pattern=#"^(?:r([+-]?[0-9])[,&/]*b([+-]?[0-9])|([+-]?[0-9])r[,&/]*([+-]?[0-9])b)$"#
            let match=try? NSRegularExpression(pattern:pattern).firstMatch(in:s,range:NSRange(s.startIndex...,in:s))
            if let m=match,writes[0xD199] != nil {
                let idx=m.range(at:1).location==NSNotFound ? 3 : 1
                for j in 0...1 {
                    guard let n=Int((s as NSString).substring(with:m.range(at:idx+j))) else {
                        issues.append("Check the red and blue shifts.")
                        break
                    }
                    writes[0xD19A+j] = .word(n)
                }
            } else {issues.append("Select White Balance and use a shift such as R+2 B-4.")}
        }
        for code in 0xD19D...0xD1A2 {
            let field=Self.labels[code]!
            guard let raw=v[field] else {continue}
            if mono && field=="Color" {manual.append("Color · "+raw);continue}
            guard let x=Double(raw),x.isFinite,(-5...5).contains(x),
                  Recipe.options(field).contains(where:{Double($0)==x}) else {issues.append("Check the value for \(field)."); continue}
            writes[code] = .word(code==0xD1A1 ? Self.nr[Int(x)+4] : Int(x*10))
        }
    }
    static func display(_ code:Int,_ data:Data)->String {
        if code==0xD18D {return (try? data.name()) ?? "Unknown"}
        guard let x=try? data.number() else {return "Unknown"}
        let signed=Int(Int16(truncatingIfNeeded:x))
        switch code {
        case 0xD190: return x==65535 ? "Auto":"DR\(x)"
        case 0xD191: return priority.first{$0.value==x}?.key.capitalized ?? "Unknown"
        case 0xD192: return (1...sims.count).contains(x) ? sims[x-1] : "Unknown"
        case 0xD195: return (1...5).contains(x) ? grain[x-1].capitalized : ([6,7].contains(x) ? "Off":"Unknown")
        case 0xD196,0xD197: return (1...3).contains(x) ? strengths[x-1].capitalized : "Unknown"
        case 0xD199: return x==0x8007 ? "Kelvin" : wb.first{$0.value==x}?.key.capitalized ?? "Other"
        case 0xD1A1: return nr.firstIndex(of:x).map{String($0-4)} ?? "Unknown"
        case 0xD19D...0xD1A0,0xD1A2: return String(Double(signed)/10)
        default:return String(signed)
        }
    }
}
