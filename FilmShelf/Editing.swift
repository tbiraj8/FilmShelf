import SwiftUI
import UniformTypeIdentifiers
import PhotosUI

struct Detail:View {
    let recipe:Recipe
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    @State private var folders=false
    @State private var comparing=false
    @State private var article=false
    @State private var deleting=false
    @State private var sending=false
    var body:some View {
        let personal=lib.mine.recipes.contains{$0.id==recipe.id}
        let issues=Plan(recipe).issues
        List {
            Section {
                HStack(spacing:18) {
                    BoxArt(recipe:recipe)
                    VStack(alignment:.leading,spacing:6) {
                        Text(recipe.name).font(.system(.title2,design:.serif,weight:.semibold))
                        Text(recipe.group).font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                if let photos=recipe.photos,!photos.isEmpty {
                    Gallery(recipe:recipe).listRowBackground(Color.clear).listRowInsets(EdgeInsets(top:10,leading:0,bottom:12,trailing:0))
                    OfflineControls(recipe:recipe)
                }
                if issues.isEmpty {
                    Button("Send to camera",systemImage:"camera"){sending=true}
                } else {
                    DisclosureGroup("Review before sending · \(issues.count)") {
                        ForEach(issues,id:\.self) { Text($0).font(.subheadline) }
                    }
                }
                Button(personal ? "Edit recipe" : "Customize a copy",systemImage:"slider.horizontal.3") { lib.draft = personal ? recipe : recipe.copyForEditing() }
                if let url=URL(string:recipe.source),url.scheme=="https" {
                    Button("Read article · \(url.host() ?? "source")",systemImage:"doc.richtext"){article=true}.sheet(isPresented:$article){Article(url:url).ignoresSafeArea()}
                }
            } footer:{
                if recipe.source.contains("fujixweekly.com") {
                    Text("Source · Fuji X Weekly. Review the original before adapting settings for the X100VI. X-Trans IV colors may render differently on X-Trans V.")
                }
            }
            if let notes=recipe.notes,!notes.isEmpty {Section("Notes"){Text(notes)}}
            fields(recipe.values,title:recipe.second == nil ? "Camera settings" : "First exposure")
            if let extra=recipe.second {fields(extra,title:"Second exposure")}
            if personal {Button("Delete recipe",role:.destructive){deleting=true}}
        }.scrollContentBackground(.hidden).background(paper).navigationTitle("Recipe").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement:.topBarTrailing) {
                Button("Collections",systemImage:"folder"){folders=true}
                Button("Compare recipes",systemImage:"rectangle.split.2x1"){comparing=true}
                ShareLink(item:recipe.shareText) { Image(systemName:"square.and.arrow.up") }
                    .accessibilityLabel("Share recipe settings")
                Star(id:recipe.id)
            }
        }
        .sheet(isPresented:$folders){FolderPicker(id:recipe.id)}
        .sheet(isPresented:$comparing){
            NavigationStack {RecipeComparison(first:recipe).toolbar{Button("Done"){comparing=false}}}
        }
        .sheet(isPresented:$sending){SendView(recipe:recipe)}
        .confirmationDialog("Delete this recipe?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Delete",role:.destructive){
                if lib.update({ $0.delete(recipe.id) }) { dismiss() }
            }
        }
    }
    func fields(_ v:[String:String],title:String) -> some View {
        Section(title) {
            ForEach(Recipe.fields.filter{v[$0] != nil},id:\.self) { key in
                LabeledContent(key,value:v[key] ?? "").font(.subheadline).padding(.vertical,3).textSelection(.enabled)
            }
        }
    }
}

struct Editor:View {
    @State var recipe:Recipe
    var cameraSlot:Int? = nil
    @State private var reviewBank=false
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    @State private var second=false
    @State private var discard=false
    @State private var reset=false
    @State private var saveError=false
    private var data:Binding<[String:String]> {
        if !second { return $recipe.values }
        return Binding(get:{recipe.second ?? [:]},set:{recipe.second=$0})
    }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Recipe name",text:$recipe.name)
                        .accessibilityIdentifier("editor.name")
                    TextField("Notes, lighting or equipment",text:Binding(get:{recipe.notes ?? ""},set:{recipe.notes=$0}),axis:.vertical)
                    if let cameraSlot {
                        Button("Review changes to C\(cameraSlot)",systemImage:"camera"){reviewBank=true}
                            .disabled(recipe.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                            .sheet(isPresented:$reviewBank){SendView(recipe:recipe,slot:cameraSlot)}
                        Text("Save keeps a copy on your shelf. Only the camera review can write settings.").font(.caption)
                    }
                    Button("Reset settings to starter values",systemImage:"arrow.counterclockwise"){reset=true}
                    if recipe.second != nil { Picker("Exposure",selection:$second){Text("First").tag(false);Text("Second").tag(true)}.pickerStyle(.segmented) }
                } footer:{
                    Text("Starter values use Provia, DR100, Auto WB and neutral adjustments. Use the arrows to choose values. Include a film simulation to send. Setting dynamic range or tones requires D Range Priority Off.")
                }
                if !Plan(recipe).issues.isEmpty {
                    Section("Review before USB transfer") {
                        ForEach(Plan(recipe).issues,id:\.self) { Text($0).font(.subheadline) }
                    }
                }
                Section("Film & light") { controls(Array(Recipe.fields.prefix(5))) }
                Section("Texture & color") { controls(Array(Recipe.fields[5..<15])) }
                Section("Shooting notes") { controls(Array(Recipe.fields.dropFirst(15))) }
                Section("Source") { TextField("https://…",text:$recipe.source).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled() }
            }.scrollContentBackground(.hidden).background(paper).scrollDismissesKeyboard(.interactively)
            .navigationTitle("Recipe editor").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Cancel"){discard=true}}
                ToolbarItem(placement:.confirmationAction){
                    Button("Save"){
                        recipe.name=recipe.name.trimmingCharacters(in:.whitespacesAndNewlines)
                        if lib.save(recipe) { dismiss(); lib.tab=1 } else { saveError=true }
                    }.disabled(recipe.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || recipe.values.isEmpty)
                }
            }
            .confirmationDialog("Replace these settings with the starter values?",isPresented:$reset,titleVisibility:.visible){
                Button("Reset settings",role:.destructive){data.wrappedValue=Recipe.starter().values}
            }
            .confirmationDialog("Discard changes?",isPresented:$discard){Button("Discard",role:.destructive){dismiss()}}
            .alert("Couldn’t save",isPresented:$saveError){Button("OK") {}} message:{Text(lib.problem ?? "Try again.")}
        }.interactiveDismissDisabled()
    }
    func controls(_ labels:[String])->some View {
        ForEach(labels,id:\.self) { key in
            let value=Binding<String>(get:{data.wrappedValue[key] ?? ""},set:{data.wrappedValue[key]=$0.isEmpty ? nil : $0})
            let options=Recipe.options(key)
            HStack {
                Text(key).frame(maxWidth:138,alignment:.leading)
                TextField(key=="WB Shift" ? "R+2 B−4" : "—",text:value,axis:.vertical)
                    .multilineTextAlignment(.trailing).autocorrectionDisabled().foregroundStyle(accent).accessibilityLabel(key)
                    .accessibilityIdentifier("editor.field.\(key)")
                if !options.isEmpty {
                    Menu {
                        ForEach(options,id:\.self){ opt in Button(opt){value.wrappedValue=opt} }
                        Button("Clear",role:.destructive){value.wrappedValue=""}
                    } label:{Image(systemName:"chevron.up.chevron.down").frame(width:26,height:30)}.accessibilityLabel("Choose \(key)")
                }
            }.font(.subheadline)
        }
    }
}

struct ImportView:View {
    @EnvironmentObject var lib:Library
    @Environment(\.dismiss) var dismiss
    @State private var picking=false
    @State private var original:PhotosPickerItem?
    @State private var copied=false
    @State private var batch=false
    @State private var input=""
    @State private var error=""
    @State private var working=false
    @State private var results=[Recipe]()
    @State private var edit:Recipe?
    @State private var job:Task<Void,Never>?
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Paste JSON, CSV, recipe text or an HTTPS link",text:Binding(get:{input},set:{input=$0;batch=false;results=[];error=""}),axis:.vertical)
                        .accessibilityIdentifier("import.input")
                        .lineLimit(4...10).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(working)
                    PhotosPicker(selection:$original,matching:.images,preferredItemEncoding:.current) {
                        Label("Extract from Fujifilm JPEG",systemImage:"photo")
                    }.disabled(working)
                    Button("Choose a file",systemImage:"folder"){picking=true}.disabled(working)
                    Button { job=Task { await read() } } label: {
                        if working {ProgressView()} else {Label("Find settings",systemImage:"text.magnifyingglass")}
                    }.disabled(working || input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                } footer:{
                    Text("JSON and CSV use starter values for missing settings. For a caption, paste one setting per line. Always review before sending.")
                }
                if !error.isEmpty { Text(error).foregroundStyle(accent) }
                if !results.isEmpty {
                    Section("Choose a recipe to review") {
                        if batch && results.count>1 {
                            Button("Save all \(results.count) recipes"){
                                if lib.update({$0.recipes.insert(contentsOf:results,at:0)}) {lib.tab=1;dismiss()}
                            }
                        }
                        ForEach(results){ r in
                            Button { edit=r } label:{
                                VStack(alignment:.leading,spacing:6) {
                                    Text(r.name).font(.headline)
                                    Text("\(r.simulation) · \(r.values.count) settings").foregroundStyle(.secondary).font(.caption)
                                }
                            }
                        }
                    }
                }
                Section("Create with AI") {
                    Button(copied ? "Prompt copied" : "Copy AI instructions",systemImage:"doc.on.doc") {
                        if let url=Bundle.main.url(forResource:"AI-Prompt",withExtension:"txt"),let prompt=try? String(contentsOf:url,encoding:.utf8){
                            UIPasteboard.general.string=prompt;copied=true
                        }
                    }
                    ForEach(["Example.json","Example.csv","Recipe.schema.json"],id:\.self){file in
                        ShareLink(item:Bundle.main.bundleURL.appending(path:file)){Label(file,systemImage:"square.and.arrow.up")}
                    }
                }
                Button("Enter manually instead") {edit=Recipe.starter()}
            }.scrollContentBackground(.hidden).background(paper)
            .navigationTitle("Import").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction){Button("Close"){dismiss()}} }
            .fileImporter(isPresented:$picking,allowedContentTypes:[.json,.commaSeparatedText,.plainText,.jpeg]) { result in
                do {
                    let url=try result.get()
                    let access=url.startAccessingSecurityScopedResource()
                    defer {if access {url.stopAccessingSecurityScopedResource()}}
                    if (try url.resourceValues(forKeys:[.contentTypeKey]).contentType)?.conforms(to:.jpeg)==true {
                        let handle=try FileHandle(forReadingFrom:url)
                        defer {try? handle.close()}
                        edit=try PhotoRecipe.extract(handle.read(upToCount:2_000_000) ?? Data())
                        return
                    }
                    guard (try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0)<=1_000_000 else {throw TransferError("Choose a UTF-8 file up to 1 MB.")}
                    input=try String(contentsOf:url,encoding:.utf8)
                    job=Task {await read()}
                } catch {self.error=error.localizedDescription}
            }
            .onChange(of:original){_,item in
                guard let item else {return}
                job=Task { @MainActor in
                    working=true;error=""
                    defer {working=false;original=nil}
                    do {
                        guard let data=try await item.loadTransferable(type:Data.self) else {throw TransferError("Choose an original JPEG.")}
                        let draft=try await Task.detached {try PhotoRecipe.extract(data)}.value
                        if !Task.isCancelled {edit=draft}
                    } catch {self.error=error.localizedDescription}
                }
            }
            .sheet(item:$edit) { r in Editor(recipe:r) }
            .onChange(of:lib.mine.recipes.first?.id){_,_ in dismiss()}

            .onDisappear {job?.cancel()}
        }
    }
    @MainActor func read() async {
        working=true; error=""; results=[];batch=false
        defer { working=false }
        let raw=input.trimmingCharacters(in:.whitespacesAndNewlines)
        do {
            if let parsed=try Exchange.parse(raw) {
                results=parsed;batch=true
                if results.count==1 {edit=results[0]}
                return
            }
        } catch {self.error=error.localizedDescription;return}
        if let url=URL(string:raw),let host=url.host(),!host.isEmpty,!raw.contains("\n") {
            guard url.scheme?.lowercased()=="https" else {error="Use an HTTPS link or paste the settings.";return}
            func canonical(_ s:String)->String { String(s.split(separator:"?").first ?? "").trimmingCharacters(in:CharacterSet(charactersIn:"/")) }
            results=lib.catalog.filter{canonical($0.source)==canonical(raw)}.map{r in var item=r.copyForEditing();item.group="Imported";return item}
            if results.isEmpty {
                do { results=try await RecipeImport.download(url) }
                catch {self.error="Couldn’t read that page. Paste the recipe text instead.";return}
            }
        } else { results=RecipeImport.parse(raw) }
        if results.isEmpty {error="No settings recognized. Try pasting the settings one per line."}
        if results.count==1 {edit=results[0]}
    }
}
