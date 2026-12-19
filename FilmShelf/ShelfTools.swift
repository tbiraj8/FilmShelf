import SwiftUI

enum ShelfTool:String,CaseIterable,Identifiable {
    case suggestions="What to shoot"
    case folders="Collections"
    case offline="Offline photos"
    case compare="Compare recipes"
    case sync="iCloud Drive"
    var id:String {"tool:"+rawValue}
    var icon:String {
        switch self {
        case .suggestions: return "sun.max"
        case .folders: return "folder"
        case .offline: return "arrow.down.circle"
        case .compare: return "rectangle.split.2x1"
        case .sync: return "icloud"
        }
    }
}

struct ShelfTools:View {
    let tool:ShelfTool
    @EnvironmentObject var lib:Library
    @EnvironmentObject var offline:OfflineStore
    @State private var conditions=Conditions()
    @State private var remove:String?
    var body:some View {
        Group {
            switch tool {
            case .suggestions:
                List {
                    Section {
                        choice("Weather",$conditions.weather,["Clear","Overcast","Rain","Fog"])
                        choice("Time",$conditions.period,["Now","Day","Early / late","Night"])
                        choice("Lighting",$conditions.lighting,["Natural","Hard sun","Artificial","Mixed"])
                    } footer:{Text("Choose the weather and light where you are. Now uses the local hour. Suggestions use the recipe’s settings and description.")}
                    Section("Try these") {
                        ForEach(conditions.picks(lib.all,hour:Calendar.current.component(.hour,from:Date())),id:\.recipe.id){ pick in
                            link(pick.recipe,description:pick.reasons.joined(separator:" · "))
                        }
                    }
                }
            case .folders:
                List {
                    FolderCreator()
                    ForEach(lib.mine.collections.keys.sorted(),id:\.self) { name in
                        let recipes=lib.all.filter{lib.mine.collections[name]?.contains($0.id)==true}
                        NavigationLink {
                            List {
                                ForEach(recipes){r in
                                    link(r).swipeActions {
                                        Button("Remove",role:.destructive){_=lib.update{$0.collections[name]?.remove(r.id)}}
                                    }
                                }
                            }.navigationTitle(name)
                            .overlay {if recipes.isEmpty {Text("Open a recipe and tap the folder icon.")}}
                        } label: {LabeledContent(name,value:String(recipes.count))}
                        .swipeActions {Button("Delete",role:.destructive){remove=name}}
                    }
                }.confirmationDialog("Delete this collection? Recipes will stay in the library.",isPresented:Binding(get:{remove != nil},set:{if !$0 {remove=nil}}),presenting:remove) { name in
                    Button("Delete collection",role:.destructive){_=lib.update{$0.collections[name]=nil}}
                }
            case .offline:
                let saved=lib.all.filter {offline.count($0)>0}
                List(saved) { recipe in
                    link(recipe,description:"\(offline.count(recipe)) of \(recipe.photos?.count ?? 0) photos saved")
                }.overlay {
                    if saved.isEmpty {ContentUnavailableView("No downloads",systemImage:"arrow.down.circle",description:Text("Open a catalog recipe and tap Save offline."))}
                }
            case .compare: RecipeComparison()
            case .sync: DriveSettings()
            }
        }.navigationTitle(tool.rawValue).navigationBarTitleDisplayMode(.inline)
    }
    func choice(_ label:String,_ value:Binding<String>,_ options:[String])->some View {
        Picker(label,selection:value){ForEach(options,id:\.self){Text($0)}}
    }
    func link(_ recipe:Recipe,description:String?=nil)->some View {
        NavigationLink(value:recipe.id) {
            VStack(alignment:.leading,spacing:5) {
                Text(recipe.name).font(.headline)
                Text(description ?? recipe.simulation).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

struct FolderCreator: View {
    var recipeID:String?=nil
    @EnvironmentObject var lib:Library
    @State private var text=""
    var body:some View {
        let name=text.trimmingCharacters(in:.whitespacesAndNewlines)
        Section {
            HStack {
                TextField("New collection",text:$text)
                Button("Create"){
                    if lib.update({$0.collections[name]=recipeID.map{[$0]} ?? []}) {text=""}
                }.buttonStyle(.borderless).disabled(name.isEmpty || name.count>60 || lib.mine.collections[name] != nil)
            }
        } footer:{Text("Try Travel, Street, Portrait or Night. Tap the folder on any recipe to organize it.")}
    }
}

struct FolderPicker:View {
    let id:String
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    var body:some View {
        NavigationStack {
            List {
                FolderCreator(recipeID:id)
                ForEach(lib.mine.collections.keys.sorted(),id:\.self) { name in
                    Toggle(name,isOn:Binding(get:{lib.mine.collections[name]?.contains(id)==true},set:{ enabled in
                        _=lib.update{ shelf in
                            if enabled {shelf.collections[name]?.insert(id)}
                            else {shelf.collections[name]?.remove(id)}
                        }
                    }))
                }
            }.navigationTitle("Collections")
            .toolbar{Button("Done"){dismiss()}}
        }
    }
}

struct RecipeComparison: View {
    @EnvironmentObject var lib:Library
    @State var first:Recipe?=nil
    @State private var second:Recipe?
    @State private var side=0
    @State private var search=""
    @State private var changes=false
    var body:some View {
        List {
            HStack {
                pick(1,first)
                Divider()
                pick(2,second)
            }.buttonStyle(.borderless)
            if let first,let second {
                Toggle("Differences only",isOn:$changes)
                section(first.values,second.values,title:"Camera settings")
                if first.second != nil || second.second != nil {
                    section(first.second ?? [:],second.second ?? [:],title:"Second exposure")
                }
            } else {Text("Choose two recipes to compare their settings.").foregroundStyle(.secondary)}
        }
        .navigationTitle("Compare recipes").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented:Binding(get:{side != 0},set:{if !$0 {side=0}})){
            NavigationStack {
                List(lib.all.filter{$0.matches(search)}) { r in
                    Button {
                        if side==1 {first=r} else {second=r}
                        side=0
                    } label:{VStack(alignment:.leading){Text(r.name);Text(r.simulation).font(.caption)}}
                }.searchable(text:$search).navigationTitle("Choose recipe")
                .toolbar{Button("Cancel"){side=0}}
            }
        }
    }
    func pick(_ n:Int,_ recipe:Recipe?)->some View {
        Button {search="";side=n} label:{
            VStack {
                if let recipe {BoxArt(recipe:recipe)}
                Text(recipe?.name ?? "Choose \(n)").font(.headline)
            }.frame(maxWidth:.infinity)
        }
    }
    func section(_ a:[String:String],_ b:[String:String],title:String)->some View {
        let fields=Recipe.fields.filter{(a[$0] != nil || b[$0] != nil) && (!changes || a[$0] != b[$0])}
        return Section(title) {
            if fields.isEmpty {Text("No differences")}
            ForEach(fields,id:\.self) { key in
                VStack(alignment:.leading,spacing:5) {
                    Text(key).font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Text(a[key] ?? "—").frame(maxWidth:.infinity,alignment:.leading)
                        Text(b[key] ?? "—").frame(maxWidth:.infinity,alignment:.leading)
                    }.foregroundStyle(a[key]==b[key] ? ink : accent)
                }
            }
        }
    }
}
