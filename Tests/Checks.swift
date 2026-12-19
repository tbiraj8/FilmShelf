import Foundation

@main struct Checks {
    @MainActor static func main() async throws {
        let catalog=try JSONDecoder().decode([Recipe].self,from:Data(contentsOf:URL(fileURLWithPath:"FilmShelf/Catalog.json")))
        precondition(catalog.count==205 && Set(catalog.map(\.source)).count==184 && Set(catalog.map(\.id)).count==205)
        let fields=Set(Recipe.fields)
        let examples = try ["Example.json","Example.csv"].map{ name in try Exchange.parse(String(contentsOfFile:"FilmShelf/"+name,encoding:.utf8))! }
        precondition(examples[0].count==1 && examples[1].count==2 && examples[0][0].values==examples[1][0].values)
        precondition(Plan(examples[0][0]).issues.isEmpty && Plan(examples[1][1]).issues.isEmpty)
        let single=try Exchange.parse(#"{"name":"My test","color":1}"#)!
        precondition(single[0].values["Dynamic Range"]=="DR100" && single[0].values["Color"]=="1")
        for invalidText in [#"{"name":"Bad","wbBlue":10}"#,#"{"name":"Bad","color":true}"#,#"{"name":"Bad","noSuchKey":7}"#,#"{"name":"Bad","grainEffect":"?"}"#] {
            do {_=try Exchange.parse(invalidText);fatalError("Accepted invalid input")} catch {}
        }
        precondition(catalog.allSatisfy{!($0.photos ?? []).isEmpty && $0.photos!.allSatisfy{URL(string:$0)?.scheme=="https"}})
        print("JSON, CSV, defaults, and validation passed. Photo references:",catalog.compactMap(\.photos).flatMap{$0}.count)

        for r in catalog {
            precondition(Set(r.values.keys).isSubset(of:fields))
            precondition(Set((r.second ?? [:]).keys).isSubset(of:fields))
        }
        print("Catalog:",catalog.count,"· direct transfer candidates:",catalog.filter{Plan($0).issues.isEmpty}.count)
        let imported=RecipeImport.parse("Warm light\nFilm Simulation: Classic Chrome\nDynamic Range: DR200\nWB: Auto\nWB Shift: R+2 B-4\nHighlight: -0.5\nColor: +3\nHigh ISO NR: -4\nGrain: Weak, Small")
        precondition(imported.count==1 && imported[0].name=="Warm light")
        let plan=Plan(imported[0])
        precondition(plan.issues.isEmpty && plan.writes[0xD19A] == .word(2) && plan.writes[0xD19B] == .word(-4))
        precondition(plan.writes[0xD19D] == .word(-5) && plan.writes[0xD1A1] == .word(0x8000))
        let parsed=RecipeImport.parse("<p><strong>Classic Chrome<br>Dynamic Range: DR400<br />Color: +2<br />White Balance: Daylight, +2 Red &amp; -5 Blue</strong></p>",source:"https://example.org")
        precondition(parsed.count==1 && Plan(parsed[0]).writes[0xD19B] == .word(-5))
        var invalid=imported[0]
        invalid.values["Shadow"]="9"
        precondition(!Plan(invalid).issues.isEmpty)
        let named=Data.ptpString("Test")
        let name=try named.name()
        precondition(name=="Test")
        precondition(PTP.packet(0x1015,0xD18C,1)==Data([16,0,0,0,1,0,0x15,0x10,1,0,0,0,0x8c,0xd1,0,0]))
        var info=Data(repeating:0,count:8)
        info.append(.ptpString("Fuji"));info.append(Data(repeating:0,count:22))
        for text in ["FUJIFILM","X100VI","1.32","mock"] {info.append(.ptpString(text))}
        var selected=1, writes=0
        var memory=Dictionary(uniqueKeysWithValues:Plan.order.map{($0,Data.word(0))})
        memory[0xD18D]=named
        var fail=false
        var backed=false
        let session=BankSession { op,key,out in
            if op==0x1001 {return info}
            let k=key!
            if k==0xD18C {
                if let out {selected=try out.number()}
                return Data.word(selected)
            }
            precondition(selected==3)
            if let out {
                precondition(backed && op==0x1016)
                writes+=1
                if !fail {memory[k]=out}
                return Data()
            }
            return memory[k]!
        }
        func preview() async throws->Preview {try await session.run(slot:3,plan:plan){_ in fatalError()}}
        let p=try await preview()
        precondition(selected==1 && writes==0)
        memory[0xD18D] = .ptpString("Changed")
        do {
            _=try await session.run(slot:3,plan:plan,expected:p){_ in fatalError()}
            fatalError("Stale preview accepted")
        } catch { precondition(writes==0 && selected==1) }
        let next=try await preview()
        fail=true
        do {
            _=try await session.run(slot:3,plan:plan,expected:next){_ in backed=true}
            fatalError("Ignored write went undetected")
        } catch {precondition(writes==1 && selected==1)}
        fail=false
        _=try await session.run(slot:3,plan:plan,expected:next){_ in backed=true}
        let final=try await preview()
        precondition(selected==1 && final.differences.isEmpty && writes>1)
        print("Import, packet, validation, stale slot, ignored write, backup, readback and selector restoration passed.")
    }
}
