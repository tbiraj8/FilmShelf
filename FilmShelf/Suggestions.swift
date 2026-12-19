import Foundation

struct Conditions:Equatable {
    var weather="Clear"
    var lighting="Natural"
    var period="Now"
    static func time(hour:Int) -> String {
        switch hour {
        case 6...8,17...19: return "Early / late"
        case 9...16: return "Day"
        default: return "Night"
        }
    }
    func reasons(_ r:Recipe,hour:Int) -> [String] {
        var reasons=[String]()
        let dr=r.values["Dynamic Range"] ?? ""
        let time=period=="Now" ? Self.time(hour:hour) : period
        if weather=="Clear" && dr=="DR400" {reasons.append("DR400 for bright skies")}
        if weather=="Overcast" && ["Velvia","Classic Negative","Classic Chrome"].contains(r.family) {reasons.append("Defined colors in flat light")}
        if weather=="Rain" && (r.mono || r.family=="Classic Chrome") {reasons.append("Emphasizes reflections")}
        if weather=="Fog" && (r.mono || r.family=="Eterna") {reasons.append("Muted palette for haze")}
        if time=="Night" && (dr=="DR100" || dr=="Auto" || r.matches("night")) {reasons.append("Flexible in low light")}
        if time=="Early / late" && (r.matches("warm") || r.matches("portra") || r.matches("gold")) {reasons.append("Warm color for low sun")}
        if time=="Day" && r.matches("daylight") {reasons.append("Daylight white balance")}
        if lighting=="Hard sun" && (Double(r.values["Highlight"] ?? "") ?? 0)<0 {reasons.append("Softer highlights")}
        if lighting=="Artificial" && (r.mono || r.matches("auto white") || r.matches("incandescent")) {reasons.append("Handles artificial light")}
        if lighting=="Mixed" && (r.mono || r.values["White Balance"]?.hasPrefix("Auto")==true) {reasons.append("Adapts to mixed colors")}
        if lighting=="Natural" && (r.matches("daylight") || r.matches("shade")) {reasons.append("Outdoor color balance")}
        return reasons
    }
    func picks(_ recipes:[Recipe],hour:Int) -> [(recipe:Recipe,reasons:[String])] {
        let scored=recipes.map { (recipe:$0,reasons:reasons($0,hour:hour)) }
        return Array(scored.filter{!$0.reasons.isEmpty}.sorted{
            $0.reasons.count > $1.reasons.count
        }.prefix(12))
    }
}
