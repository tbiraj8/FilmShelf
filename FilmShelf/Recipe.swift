import Foundation

struct Recipe: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name = ""
    var source = ""
    var group = "My recipe"
    var values = [String:String]()
    var second: [String:String]?
    var notes: String?
    var photos: [String]?
    var family:String { simulation.components(separatedBy:" (").first!.components(separatedBy:"+").first! }
    var simulation: String { values["Film Simulation"] ?? "Unspecified" }
    var mono: Bool { ["acros", "monochrome", "sepia"].contains { simulation.lowercased().hasPrefix($0) } }
    func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let settings = values.map { "\($0.key) \($0.value)" }.joined(separator:" ")
        let text = [name, group, settings, notes ?? ""].joined(separator:" ")
        return terms.allSatisfy { text.localizedStandardContains(String($0)) }
    }
    var shareText: String {
        func settings(_ data: [String:String]) -> [String] {
            Self.fields.compactMap { key in data[key].map { "\(key): \($0)" } }
        }
        var lines = ["Name: \(name)"] + settings(values)
        if let second { lines += ["", "Second exposure"] + settings(second) }
        if let notes, !notes.isEmpty { lines.append("Notes: \(notes)") }
        if !source.isEmpty { lines.append("Source: \(source)") }
        return lines.joined(separator:"\n")
    }
    static let fields = ["Film Simulation","Dynamic Range","D Range Priority","White Balance","WB Shift","Grain Effect","Color Chrome Effect","Color Chrome FX Blue","Highlight","Shadow","Color","Sharpness","Noise Reduction","Clarity","Toning","Image Quality","Aspect Ratio","ISO","Exposure Compensation"]
    static let simulations = ["Provia","Velvia","Astia","Classic Chrome","Reala Ace","PRO Neg. Hi","PRO Neg. Std","Classic Negative","Nostalgic Neg.","Eterna","Eterna Bleach Bypass","Acros","Acros+Y","Acros+R","Acros+G","Monochrome","Monochrome+Y","Monochrome+R","Monochrome+G","Sepia"]
    static func options(_ field: String) -> [String] {
        switch field {
        case "Film Simulation": return simulations
        case "Dynamic Range": return ["Auto","DR100","DR200","DR400"]
        case "D Range Priority": return ["Off","Auto","Weak","Strong"]
        case "Grain Effect": return ["Off","Weak, Small","Weak, Large","Strong, Small","Strong, Large"]
        case "Color Chrome Effect","Color Chrome FX Blue": return ["Off","Weak","Strong"]
        case "White Balance": return ["Auto","Auto White Priority","Auto Ambience Priority","Daylight","Shade","Fluorescent 1","Fluorescent 2","Fluorescent 3","Incandescent","Underwater"]
        case "Sharpness","Color": return (-4...4).map(String.init)
        case "Noise Reduction": return (-4...4).map(String.init)
        case "Clarity": return (-5...5).map(String.init)
        case "Highlight","Shadow": return ["-2","-1.5","-1","-0.5","0","+0.5","+1","+1.5","+2","+2.5","+3","+3.5","+4"]
        default: return []
        }
    }
    func copyForEditing() -> Recipe {
        var r = self
        r.id = UUID().uuidString
        r.group = "My recipe"
        return r
    }
}

enum RecipeImport {
    static let aliases = ["simulation":"Film Simulation", "film sim":"Film Simulation","film":"Film Simulation","dr":"Dynamic Range","grain":"Grain Effect","grain size":"Grain Size","color chrome":"Color Chrome Effect","color chrome effect blue":"Color Chrome FX Blue","color chrome blue":"Color Chrome FX Blue","chrome fx blue":"Color Chrome FX Blue","wb":"White Balance","white balance shift":"WB Shift","wb shift":"WB Shift","highlight tone":"Highlight","highlights":"Highlight","shadow tone":"Shadow","shadows":"Shadow","colour":"Color","high iso nr":"Noise Reduction","high iso noise reduction":"Noise Reduction","nr":"Noise Reduction","sharpening":"Sharpness","exposure comp":"Exposure Compensation","ev":"Exposure Compensation","b&w toning":"Toning","monochromatic color":"Toning","name":"Name","recipe name":"Name"]
    static func plain(_ raw: String) -> String {
        var s = raw
        for (pattern,replacement) in [
            (#"(?is)<(script|style|noscript|svg|footer|nav)\b[^>]*>.*?</\1\s*>"#,""),
            (#"(?i)<(?:br\b[^>]*|/(?:p|div|li|tr|h[1-6]))\s*/?>"#,"\n"),
            (#"(?i)</(?:td|th)>"#," "), (#"<[^>]+>"#,""),
            ("&amp;","&"),("&nbsp;"," "),("&#8217;","’"),("&#8211;","–"),("&#8722;","-"),("&#038;","&"),("&#43;","+"),("&quot;","\""),("&#39;","'"),("−","-")
        ] { s = s.replacingOccurrences(of: pattern, with: replacement,options:.regularExpression) }
        return s
    }
    static func parse(_ raw: String, source: String = "") -> [Recipe] {
        var r = Recipe(source: source,group:"Imported")
        var found = [Recipe]()
        var lastTitle = ""
        func finish() {
            if !r.values.isEmpty {
                if let size = r.values.removeValue(forKey:"Grain Size") {
                    r.values["Grain Effect"] = [r.values["Grain Effect"],size].compactMap{$0}.joined(separator:", ")
                }
                if r.name.isEmpty { r.name = lastTitle.isEmpty ? r.simulation + " recipe" : lastTitle }
                found.append(r)
            }
            r = Recipe(source:source,group:"Imported")
            lastTitle = ""
        }
        let names = aliases.merging(Dictionary(uniqueKeysWithValues:(Recipe.fields + ["Notes","Source"]).map{($0.lowercased(),$0)})){a,_ in a}
        let keys = names.keys.sorted{$0.count > $1.count}
        for item in plain(raw).components(separatedBy:.newlines) {
            let line = item.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn:"•*–-")))
                .replacingOccurrences(of: #"[–−](?=[0-9])"#, with:"-", options:.regularExpression)
            guard !line.isEmpty, line.count < 155 else { continue }
            let lower = line.lowercased()
            var field: String?
            var value = ""
            if let sim = Recipe.simulations.first(where:{$0.lowercased()==lower}) {
                field = "Film Simulation"; value = sim
            } else if lower.hasPrefix("acros (") || lower.hasPrefix("monochrome (") || lower=="classic neg." {
                field = "Film Simulation"; value = line
            } else if ["dr100","dr200","dr400"].contains(lower) {
                field = "Dynamic Range"; value = line.uppercased()
            } else if let key = keys.first(where:{ lower.hasPrefix($0) && line.count > $0.count && ":： =–\t".contains(line.dropFirst($0.count).first!) }) {
                field = names[key]
                value = String(line.dropFirst(key.count).drop(while:{":： =–\t".contains($0)}))
                if value.count>55, !line.contains(":") { continue }
            }
            guard let field, !value.isEmpty else {
                if line.count<60 && !line.contains(":") && !line.contains("http") { lastTitle=line }
                continue
            }
            if (field=="Film Simulation" && r.values[field] != nil) || (field=="Name" && !r.values.isEmpty) { finish() }
            if field=="Name" { r.name=value; continue }
            if field=="Notes" { r.notes=value; continue }
            if field=="Source" {
                if source.isEmpty, let url=URL(string:value),url.scheme=="https",url.host() != nil { r.source=value }
                continue
            }
            if r.values.isEmpty && r.name.isEmpty && !lastTitle.isEmpty { r.name=lastTitle }
            r.values[field]=value
        }
        finish()
        return found.filter { $0.values.count >= (source.isEmpty ? 1 : 3) }
    }
    static func download(_ url: URL) async throws -> [Recipe] {
        var request = URLRequest(url:url,timeoutInterval:20)
        request.setValue("text/html, text/plain",forHTTPHeaderField:"Accept")
        let session = URLSession(configuration:.ephemeral)
        defer { session.invalidateAndCancel() }
        let (bytes,response) = try await session.bytes(for:request)
        guard let http=response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              response.url?.scheme=="https", response.mimeType?.hasPrefix("text/")==true else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            if data.count >= 3_000_000 { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return parse(String(decoding:data,as:UTF8.self),source:url.absoluteString)
    }
}
