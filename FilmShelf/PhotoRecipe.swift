import Foundation

// Only follow the EXIF IFD and Fujifilm MakerNote inside a bounded JPEG APP1 segment.
// Tag reference: https://exiftool.sourceforge.net/TagNames/FujiFilm.html
enum PhotoRecipe {
    private struct Directory {
        let data: [UInt8]
        let little: Bool
        func number(_ offset:Int,_ size:Int) throws -> Int {
            guard offset >= 0, offset+size <= data.count else {throw TransferError("Truncated EXIF value.")}
            var value=0
            for index in 0..<size {value = value << 8 | Int(data[offset + (little ? size-1-index : index)])}
            return value
        }
        func fields(_ start:Int) throws -> [Int:Int] {
            let count=try number(start,2)
            guard start+2+12*count <= data.count else {throw TransferError("Incomplete EXIF directory.")}
            var fields=[Int:Int]()
            for index in 0..<count {
                let entry=start+2+index*12
                fields[try number(entry,2)]=entry
            }
            return fields
        }
        func bytes(_ entry:Int) throws -> [UInt8] {
            let size=try number(entry+4,4)
            let offset=size>4 ? try number(entry+8,4) : entry+8
            guard offset+size<=data.count else {throw TransferError("Invalid EXIF length.")}
            return Array(data[offset..<(offset+size)])
        }
    }

    static func extract(_ jpeg:Data) throws -> Recipe {
        let error=TransferError("Choose an original Fujifilm JPEG with intact MakerNotes. Edited images may have lost the settings.")
        guard jpeg.starts(with:[0xff,0xd8]) else { throw error }
        let bytes=[UInt8](jpeg.prefix(2_000_000))
        var pos=2
        while pos+4<=bytes.count,bytes[pos]==0xff {
            let marker=bytes[pos+1]
            if marker==0xff {pos+=1;continue}
            if marker==0xda || marker==0xd9 {break}
            let length=Int(bytes[pos+2])*256+Int(bytes[pos+3])
            let end=pos+2+length
            guard length>=2,end<=bytes.count else {throw error}
            defer {pos=end}
            guard marker==0xe1,length>=16,bytes[(pos+4)..<end].starts(with:Array("Exif\0\0".utf8)) else {continue}
            let tiff=Array(bytes[(pos+10)..<end])
            guard tiff.starts(with:[73,73]) || tiff.starts(with:[77,77]) else {throw error}
            let root=Directory(data:tiff,little:tiff[0]==73)
            guard try root.number(2,2)==42 else {throw error}
            let first=try root.fields(root.number(4,4))
            guard let pointer=first[0x8769] else {throw error}
            let exif=try root.fields(root.number(pointer+8,4))
            guard let entry=exif[0x927c],try root.number(entry+2,2)==7 else {throw error}
            let note=try root.bytes(entry)
            guard note.starts(with:Array("FUJIFILM".utf8)) else {throw error}
            let fuji=Directory(data:note,little:true)
            var tags=[Int:Int]()
            for (key,e) in try fuji.fields(fuji.number(8,4)) {
                let type=try fuji.number(e+2,2), count=try fuji.number(e+4,4)
                if type==9,count==2,key==0x100a {
                    let offset=try fuji.number(e+8,4)
                    for n in 0...1 {tags[key+n*0x10000]=Int(Int32(truncatingIfNeeded:try fuji.number(offset+4*n,4)))}
                } else if count==1 {
                    if type==3 {tags[key]=try fuji.number(e+8,2)}
                    if type==9 {tags[key]=Int(Int32(truncatingIfNeeded:try fuji.number(e+8,4)))}
                }
            }
            var model="Fujifilm"
            if let field=first[0x110],try root.number(field+2,2)==2 {
                model=String(decoding:try root.bytes(field).prefix(40).prefix(while:{$0 != 0}),as:UTF8.self)
            }
            var r=try decode(tags,model:model)
            if let iso=exif[0x8827],try root.number(iso+2,2)==3,try root.number(iso+4,4)==1 {
                r.values["ISO"]=String(try root.number(iso+8,2))
            }
            return r
        }
        throw error
    }

    static func decode(_ tags:[Int:Int],model:String) throws -> Recipe {
        var v=[String:String]()
        func map(_ key:Int,_ label:String,_ values:[Int:String]) {
            if let n=tags[key],let value=values[n] {v[label]=value}
        }
        map(0x1401,"Film Simulation",[0:"Provia",0x120:"Astia",0x200:"Velvia",0x400:"Velvia",
            0x500:"PRO Neg. Std",0x501:"PRO Neg. Hi",0x600:"Classic Chrome",0x700:"Eterna",
            0x800:"Classic Negative",0x900:"Eterna Bleach Bypass",0xa00:"Nostalgic Neg.",0xb00:"Reala Ace"])
        map(0x1003,"Film Simulation",[0x300:"Monochrome",0x301:"Monochrome+R",0x302:"Monochrome+Y",0x303:"Monochrome+G",
            0x310:"Sepia",0x500:"Acros",0x501:"Acros+R",0x502:"Acros+Y",0x503:"Acros+G"])
        map(0x1003,"Color",[0:"0",0x80:"1",0x100:"2",0xc0:"3",0xe0:"4",0x180:"-1",0x400:"-2",0x4c0:"-3",0x4e0:"-4"])
        map(0x1001,"Sharpness",[0:"-4",1:"-3",2:"-2",0x82:"-1",3:"0",0x84:"1",4:"2",5:"3",6:"4"])
        map(0x100e,"Noise Reduction",[0:"0",0x180:"1",0x100:"2",0x1c0:"3",0x1e0:"4",0x280:"-1",0x200:"-2",0x2c0:"-3",0x2e0:"-4"])
        map(0x1002,"White Balance",[0:"Auto",1:"Auto White Priority",2:"Auto Ambience Priority",
            0x100:"Daylight",0x200:"Shade",0x300:"Fluorescent 1",0x301:"Fluorescent 2",0x302:"Fluorescent 3",0x400:"Incandescent",0x600:"Underwater"])
        if tags[0x1002]==0xff0,let k=tags[0x1005],(2500...10000).contains(k) {v["White Balance"]="\(k)K"}
        if model.uppercased().contains("X100VI"),let r=tags[0x100a],let b=tags[0x1100a],
           [r,b].allSatisfy({abs($0)<=180 && $0%20==0}) {v["WB Shift"]="R\(r/20) B\(b/20)"}
        if tags[0x1402]==0 {v["Dynamic Range"]="Auto"}
        else {map(0x1403,"Dynamic Range",[100:"DR100",200:"DR200",400:"DR400"])}
        for (id,label) in [(0x1041,"Highlight"),(0x1040,"Shadow")] {
            if let n=tags[id],(-64...32).contains(n),n%8==0 {
                v[label]=n%16==0 ? String(-n/16) : String(Double(-n)/16)
            }
        }
        if let n=tags[0x100f],abs(n)<=5000,n%1000==0 {v["Clarity"]=String(n/1000)}
        let strength=[0:"Off",32:"Weak",64:"Strong"]
        map(0x1048,"Color Chrome Effect",strength)
        map(0x104e,"Color Chrome FX Blue",strength)
        if let n=tags[0x1047] {
            if n==0 {v["Grain Effect"]="Off"}
            else if let grain=[16:"Weak",32:"Weak",48:"Strong",64:"Strong"][n],
                    let size=[16:"Small",32:"Large"][[16,48].contains(n) ? 16 : tags[0x104c] ?? 0] {
                v["Grain Effect"]="\(grain), \(size)"
            }
        }
        guard !v.isEmpty else {throw TransferError("No supported film settings found.")}
        let missing=Recipe.fields.prefix(14).filter{v[$0]==nil}.joined(separator:", ")
        return Recipe(name:v["Film Simulation"] ?? "JPEG recipe",group:"Imported",values:v,
                      notes:"From \(model) JPEG. Review settings before use. Missing or inactive fields include \(missing).")
    }
}
