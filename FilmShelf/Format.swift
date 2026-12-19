import Foundation
import CoreFoundation

extension Recipe {
    static func starter()->Recipe {
        Recipe(values:["Film Simulation":"Provia","Dynamic Range":"DR100","D Range Priority":"Off","White Balance":"Auto","WB Shift":"R0 B0","Grain Effect":"Off","Color Chrome Effect":"Off","Color Chrome FX Blue":"Off","Highlight":"0","Shadow":"0","Color":"0","Sharpness":"0","Noise Reduction":"0","Clarity":"0"])
    }
}

enum Exchange {
    static let labels = ["filmSimulation":"Film Simulation","dynamicRange":"Dynamic Range","whiteBalance":"White Balance","grainEffect":"Grain Effect","colorChromeEffect":"Color Chrome Effect","colorChromeFXBlue":"Color Chrome FX Blue","highlight":"Highlight","shadow":"Shadow","color":"Color","sharpness":"Sharpness","noiseReduction":"Noise Reduction","clarity":"Clarity","iso":"ISO","exposureCompensation":"Exposure Compensation"]
    static let numeric:Set<String>=["wbRed","wbBlue","highlight","shadow","color","sharpness","noiseReduction","clarity"]
    static let keys=Set(labels.keys).union(["name","source","notes","wbRed","wbBlue"])
    static func parse(_ input:String)throws->[Recipe]? {
        var raw=input.replacingOccurrences(of:"\u{FEFF}",with:"").trimmingCharacters(in:.whitespacesAndNewlines)
        if raw.hasPrefix("~~~") || raw.hasPrefix("\u{60}\u{60}\u{60}") {
            raw=raw.components(separatedBy:"\n").dropFirst().dropLast().joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
        }
        guard raw.utf8.count<=1_000_000 else {throw TransferError("Use a file smaller than 1 MB.")}
        let rows:[[String:Any]]
        if raw.hasPrefix("{") || raw.hasPrefix("[") {
            let decoded:Any
            do {decoded=try JSONSerialization.jsonObject(with:Data(raw.utf8))}
            catch { throw TransferError("Invalid JSON. Use double quotes and write positive numbers without a + sign.") }
            if let one=decoded as? [String:Any] {rows=[one]}
            else if let many=decoded as? [[String:Any]] {rows=many}
            else {throw TransferError("Expected a recipe object or an array of objects.")}
        } else if let header=raw.split(whereSeparator:\.isNewline).first,header.contains(","),header.split(separator:",").contains(where:{$0.trimmingCharacters(in:CharacterSet(charactersIn:" \""))=="name"}) {
            rows=try csv(raw)
        } else {return nil}
        guard (1...100).contains(rows.count) else {throw TransferError("Import between 1 and 100 recipes at once.")}
        return try rows.enumerated().map{index,row in
            do {return try make(row)}
            catch { throw TransferError("Recipe \(index+1) · \(error.localizedDescription)") }
        }
    }
    private static func make(_ row:[String:Any])throws->Recipe {
        if let bad=Set(row.keys).subtracting(keys).sorted().first {throw TransferError("Unknown field ‘\(bad)’. Check the template.")}
        var r=Recipe.starter()
        r.group="Imported"
        var values=[String:String]()
        for (key,value) in row {
            if numeric.contains(key) {
                guard let n=value as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID(),n.doubleValue.isFinite else {throw TransferError("\(key) needs a number.")}
                let x=n.doubleValue
                if key=="wbRed" || key=="wbBlue" {
                    guard (-9...9).contains(x) && x.rounded()==x else {throw TransferError("\(key) must be an integer from -9 to 9.")}
                } else if !Recipe.options(labels[key]!).contains(where:{Double($0)==x}) {throw TransferError("\(key) is out of range or has an invalid increment.")}
                values[key]=x.rounded()==x ? String(Int(x)) : String(x)
            } else {
                guard let s=value as? String else {throw TransferError("\(key) needs text.")}
                let limit=["name":80,"notes":2000,"source":2048][key] ?? 120
                guard s.count<=limit else {throw TransferError("\(key) is longer than \(limit) characters.")}
                if let label=labels[key],!Recipe.options(label).isEmpty,!Recipe.options(label).contains(s) {
                    let kelvin=key=="whiteBalance" && s.hasSuffix("K") && (2500...10000).contains(Int(s.dropLast()) ?? 0)
                    guard kelvin else {throw TransferError("Unsupported \(key) ‘\(s)’. Check the template.")}
                }
                values[key]=s
            }
        }
        r.name=values["name"]?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        guard !r.name.isEmpty else {throw TransferError("Add a name.")}
        if let source=values["source"] {
            guard let u=URL(string:source),u.scheme=="https",u.host() != nil,!source.contains(where:\.isWhitespace) else {throw TransferError("Use an HTTPS source link or omit source.")}
            r.source=source
        }
        r.notes=values["notes"]
        for (key,label) in labels {if let val=values[key] {r.values[label]=val}}
        r.values["WB Shift"]="R"+(values["wbRed"] ?? "0")+" B"+(values["wbBlue"] ?? "0")
        return r
    }
    private static func csv(_ raw:String)throws->[[String:Any]] {
        var lines=[[String]](),row=[String](),cell=""
        var quoted=false, closed=false
        let chars=Array(raw.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n")+"\n")
        var i=0
        while i<chars.count {
            let c=chars[i];i+=1
            if quoted {
                if c=="\"" {
                    if i<chars.count && chars[i]=="\"" {cell.append("\"");i+=1}
                    else {quoted=false;closed=true}
                } else {cell.append(c)}
            } else if c=="," || c=="\n" {
                row.append(cell.trimmingCharacters(in:.whitespacesAndNewlines));cell="";closed=false
                if c=="\n" {
                    if row.contains(where:{!$0.isEmpty}) {lines.append(row)}
                    row=[]
                }
            } else if c=="\"" && cell.isEmpty && !closed {quoted=true}
            else if !closed {cell.append(c)}
            else if !c.isWhitespace {throw TransferError("Unexpected character after a CSV quote.")}
        }
        guard !quoted,let headings=lines.first,Set(headings).count==headings.count,Set(headings).isSubset(of:keys) else {throw TransferError("Check CSV quotes and column names. Use the example header.")}
        return try lines.dropFirst().enumerated().map{j,cells in
            guard cells.count==headings.count else {throw TransferError("CSV row \(j+2) has the wrong number of columns. Quote values containing commas.")}
            var object=[String:Any]()
            for (key,value) in zip(headings,cells) where !value.isEmpty {
                if numeric.contains(key) {
                    guard let number=Double(value),number.isFinite else {throw TransferError("CSV row \(j+2) needs a number for \(key).")}
                    object[key]=NSNumber(value:number)
                } else {object[key]=value}
            }
            return object
        }
    }
}
