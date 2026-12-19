import SwiftUI

func adaptive(_ light:UIColor,_ dark:UIColor)->Color {
    Color(uiColor:UIColor { trait in trait.userInterfaceStyle == .dark ? dark : light })
}
let paper=adaptive(UIColor(red:0.967,green:0.955,blue:0.924,alpha:1),UIColor(red:0.071,green:0.076,blue:0.070,alpha:1))
let ink=adaptive(UIColor(white:0.105,alpha:1),UIColor(white:0.95,alpha:1))
let accent=adaptive(UIColor(red:0.73,green:0.235,blue:0.105,alpha:1),UIColor(red:1,green:0.57,blue:0.38,alpha:1))
@MainActor final class Library: ObservableObject {
    struct Personal: Codable {
        var recipes = [Recipe]()
        var stars = Set<String>()
    }
    @Published var mine = Personal()
    @Published var problem: String?
    @Published var draft: Recipe?
    @Published var importing = false
    @Published var tab = 0
    let catalog: [Recipe]
    private let file = URL.documentsDirectory.appending(path:"FilmShelf.json")
    #if DEBUG
    private let temporaryLibrary = ProcessInfo.processInfo.arguments.contains("-FilmShelfUITest")
    #else
    private let temporaryLibrary = false
    #endif
    init() {
        do {
            let data = try Data(contentsOf: Bundle.main.bundleURL.appending(path:"Catalog.json"))
            catalog = try JSONDecoder().decode([Recipe].self,from:data)
        } catch { catalog = []; problem = error.localizedDescription }
        if !temporaryLibrary && FileManager.default.fileExists(atPath:file.path) {
            do { mine=try JSONDecoder().decode(Personal.self, from:Data(contentsOf:file)) }
            catch { problem = "Couldn’t read your recipes. \(error.localizedDescription)"; locked = true }
        }
    }
    private var locked = false
    func update(_ edit: (inout Personal)->Void) -> Bool {
        guard !locked else { problem="Recipe file unavailable. Your original file has been preserved."; return false }
        var next=mine
        edit(&next)
        do {
            if !temporaryLibrary { try JSONEncoder().encode(next).write(to:file,options:.atomic) }
            mine=next
            return true
        }
        catch { problem=error.localizedDescription; return false }
    }
    func star(_ id:String) {
        _ = update { if !$0.stars.insert(id).inserted { $0.stars.remove(id) } }
    }
    func save(_ recipe:Recipe) -> Bool {
        update { $0.recipes.removeAll{$0.id==recipe.id}; $0.recipes.insert(recipe,at:0) }
    }
}

@main struct FilmShelfApp: App {
    @AppStorage("appearance") private var appearance="System"
    @StateObject private var library = Library()
    @StateObject private var usb = USBDiscovery()
    var body: some Scene {
        WindowGroup {
            TabView(selection:$library.tab) {
                Shelf(personal:false).tabItem{Label("Library",systemImage:"books.vertical")}.tag(0)
                Shelf(personal:true).tabItem{Label("My shelf",systemImage:"bookmark")}.tag(1)
                Studio().tabItem{Label("Gemini",systemImage:"sparkles")}.tag(3)
                CameraView().tabItem{Label("Camera",systemImage:"camera")}.tag(2)
            }
            .sheet(item:$library.draft) { recipe in Editor(recipe:recipe) }
            .sheet(isPresented:$library.importing) { ImportView() }
            .alert("Library",isPresented:Binding(get:{library.problem != nil},set:{_ in library.problem=nil})) { Button("OK"){} } message: { Text(library.problem ?? "") }
            .environmentObject(library).environmentObject(usb).tint(accent).preferredColorScheme(appearance=="System" ? nil : appearance=="Dark" ? .dark : .light)
        }
    }
}

struct BoxArt: View {
    let recipe:Recipe
    var body: some View {
        let ink=Color(white:0.105),paper=Color(white:0.96)
        let name = recipe.name.lowercased()
        let tone:Color = recipe.mono ? Color(white:0.76) :
            name.contains("portra") ? Color(red:0.98,green:0.68,blue:0.49) :
            name.contains("kod") ? Color(red:1,green:0.77,blue:0.20) :
            name.contains("fuji") ? Color(red:0.38,green:0.75,blue:0.54) :
            [Color(red:0.48,green:0.71,blue:0.8),Color(red:0.97,green:0.62,blue:0.42),Color(red:0.78,green:0.7,blue:0.88),Color(red:0.69,green:0.74,blue:0.45)][recipe.name.utf8.reduce(0){($0+Int($1))%4}]
        let number=recipe.name.split(separator:" ").first(where:{$0.first?.isNumber == true})
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:3) {
                ForEach(0..<7,id:\.self) { _ in RoundedRectangle(cornerRadius:1).fill(paper).frame(width:4,height:4) }
            }.frame(width:62,height:10).background(ink)
            VStack(alignment:.leading,spacing:0) {
                Text(String(recipe.simulation.uppercased().prefix(9))).font(.system(size:7,weight:.heavy,design:.monospaced))
                Text(number.map(String.init) ?? (recipe.mono ? "B&W" : "35")).font(.system(size:24,weight:.black,design:.rounded)).italic().lineLimit(1).minimumScaleFactor(0.5)
            }.padding(.horizontal,6).frame(width:62,height:42,alignment:.leading)
            Rectangle().fill(recipe.mono ? .white : accent).frame(height:5)
            Rectangle().fill(ink).frame(height:3)
            Text("135     •     36").font(.system(size:7,weight:.bold,design:.monospaced)).frame(width:62,height:13)
        }.frame(width:62).foregroundStyle(ink).background(tone.gradient).clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).stroke(.black.opacity(0.13)))
        .shadow(color:.black.opacity(0.09),radius:2,y:2).accessibilityHidden(true)
    }
}

struct Shelf:View {
    let personal:Bool
    @EnvironmentObject var lib:Library
    @AppStorage("appearance") private var appearance="System"
    @State private var article=false
    @State private var family="All"
    @State private var query=""
    @State private var filter="All"
    @State private var path=[String]()
    @State private var alphabetical=false
    private var filtering: Bool { filter != "All" || family != "All" || !query.isEmpty }
    private func resetFilters() {
        filter="All"; family="All"; query=""
    }
    private func filtered(_ source:[Recipe]) -> [Recipe] {
        let results = source.filter { r in
            guard (family=="All" || r.family==family), r.matches(query) else { return false }
            switch filter {
            case "Favorites": return lib.mine.stars.contains(r.id)
            case "Color": return !r.mono
            case "B&W": return r.mono
            case "Created": return r.group=="My recipe"
            case "Imported": return r.group=="Imported"
            case "Gemini": return r.group=="Gemini"
            case "Needs review": return !Plan(r).issues.isEmpty
            case "USB candidates": return Plan(r).issues.isEmpty
            default: return true
            }
        }
        return alphabetical ? results.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } : results
    }
    var body: some View {
        let source = (personal ? lib.mine.recipes + lib.catalog.filter{lib.mine.stars.contains($0.id)} : lib.catalog)
        let list = filtered(source)
        NavigationStack(path:$path) {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    HStack {
                        Label("FILMSHELF",systemImage:"camera.aperture").font(.system(.caption,design:.monospaced,weight:.bold)).tracking(1.5)
                        Spacer()
                        Menu {
                            Picker("Appearance",selection:$appearance) {
                                ForEach(["System","Light","Dark"],id:\.self){Text($0)}
                            }.pickerStyle(.inline)
                        } label: { Image(systemName:"circle.lefthalf.filled").frame(width:40,height:44).foregroundStyle(ink) }.accessibilityLabel("Appearance")
                        Menu {
                            Button("New recipe",systemImage:"slider.horizontal.3"){ lib.draft=Recipe.starter() }
                            Button("Paste link or settings",systemImage:"doc.on.clipboard"){lib.importing=true}
                        } label: {
                            Image(systemName:"plus").font(.title3.bold()).foregroundStyle(paper).frame(width:44,height:44).background(ink,in:Circle())
                        }.accessibilityLabel("Add recipe")
                    }
                    Text(personal ? "My shelf" : "Film recipes").font(.system(size:40,weight:.semibold,design:.serif)).tracking(-1.5)
                    if personal { HStack { Button("New recipe",systemImage:"plus"){lib.draft=Recipe.starter()}.buttonStyle(.borderedProminent); Button("Import",systemImage:"doc.on.clipboard"){lib.importing=true}.buttonStyle(.bordered) } }
                    HStack {
                        Image(systemName:"magnifyingglass")
                        TextField("Search recipes, settings or notes",text:$query).autocorrectionDisabled()
                            .textInputAutocapitalization(.never).submitLabel(.search).accessibilityIdentifier("shelf.search")
                        if !query.isEmpty { Button {query=""} label:{Image(systemName:"xmark.circle.fill")}.accessibilityLabel("Clear search") }
                    }.padding(13).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:14))
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach((personal ? ["All","Favorites","Created","Imported","Gemini"] : ["All","Color","B&W","Favorites"]) + ["USB candidates","Needs review"],id:\.self) { label in
                                Button(label){filter=label}.font(.subheadline.weight(.medium)).padding(.horizontal,15).padding(.vertical,9)
                                    .background(filter==label ? ink : ink.opacity(0.065),in:Capsule()).foregroundStyle(filter==label ? paper : ink)
                            }
                        }
                    }
                    if !source.isEmpty {
                        HStack(spacing:16) {
                        Menu {
                            Button("All film simulations"){family="All"}
                            ForEach(Set(source.map(\.family)).sorted(),id:\.self){ f in
                                Button("\(f) (\(source.filter{$0.family==f}.count))"){family=f}
                            }
                        } label:{
                            HStack {
                                Image(systemName:"line.3.horizontal.decrease.circle")
                                Text(family=="All" ? "All film simulations" : family)
                                Spacer()
                                Image(systemName:"chevron.down")
                            }.font(.subheadline.weight(.medium))
                        }
                        Button { alphabetical.toggle() } label: {
                            Label(alphabetical ? "A–Z" : "Sort",systemImage:"arrow.up.arrow.down")
                                .font(.subheadline.weight(.medium))
                        }.accessibilityLabel(alphabetical ? "Restore original order" : "Sort by name")
                        }
                    }
                    if filtering {
                        HStack {
                            if filter=="USB candidates" {
                                Text("Passed app checks. Camera verification pending.").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Clear filters"){resetFilters()}.font(.subheadline)
                        }
                    }
                    HStack {
                        Text(personal ? "ON THIS IPHONE" : "FUJI X WEEKLY  /  X-TRANS IV")
                        Spacer()
                        Text("\(list.count)")
                    }.font(.system(.caption2,design:.monospaced,weight:.semibold)).tracking(1).foregroundStyle(.secondary).padding(.top,6)
                    if list.isEmpty {
                        ContentUnavailableView(personal && !filtering ? "Your shelf is empty" : "No matches",systemImage:"bookmark",description:Text(filtering ? "Change your search or clear the filters." : "Tap the heart on a recipe, or use + to create or import one."))
                        Button("Import a recipe"){ lib.importing=true }.frame(maxWidth:.infinity)
                    }
                    LazyVStack(spacing:0) {
                        ForEach(list) { r in
                            HStack(spacing:0) {
                                NavigationLink(value:r.id) {
                                    HStack(spacing:16) {
                                        Thumbnail(r:r)
                                        VStack(alignment:.leading,spacing:5) {
                                            Text(r.name).font(.system(.headline,design:.serif)).multilineTextAlignment(.leading)
                                            Text(r.simulation).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                            Text([r.values["Dynamic Range"],r.group].compactMap{$0}.joined(separator:"  ·  ")).font(.system(.caption2,design:.monospaced)).foregroundStyle(.secondary).lineLimit(2)
                                        }
                                        Spacer(minLength:4)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityIdentifier("recipe.\(r.id)")
                                Star(id:r.id)
                            }.padding(.vertical,13)
                            Divider()
                        }
                    }
                    if !personal {
                        Button("Original recipes by Fuji X Weekly"){article=true}.font(.footnote)
                    }
                }.padding(.horizontal,20).padding(.bottom,28)
            }.background(paper).scrollDismissesKeyboard(.immediately)
            .sheet(isPresented:$article){Article(url:URL(string:"https://fujixweekly.com/fujifilm-x-trans-iv-recipes/")!).ignoresSafeArea()}
            .toolbar(.hidden,for:.navigationBar)
            .navigationDestination(for:String.self) { id in
                if let r = (lib.mine.recipes + lib.catalog).first(where:{$0.id==id}) { Detail(recipe:r) }
            }
            .onChange(of:lib.mine.recipes.first?.id) { _,_ in if personal { resetFilters() } }
            .onChange(of:lib.tab) { _, tab in
                if personal, tab==1, let id=lib.mine.recipes.first?.id, path.last != id {
                    path=[]
                }
            }
        }
    }
}

struct Star:View {
    let id:String
    @EnvironmentObject var lib:Library
    var body:some View {
        let liked=lib.mine.stars.contains(id)
        Button { lib.star(id) } label:{
            Image(systemName:liked ? "heart.fill" : "heart").font(.title3).foregroundStyle(liked ? accent : ink.opacity(0.48)).frame(width:44,height:44)
        }.buttonStyle(.plain).accessibilityLabel(liked ? "Remove favorite" : "Favorite")
    }
}
