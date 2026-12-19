import SwiftUI
import Security

private enum PersonalKey {
    static var query:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:(Bundle.main.bundleIdentifier ?? "FilmShelf")+".gemini",
         kSecAttrAccount as String:"personal"]
    }
    static var exists:Bool {SecItemCopyMatching(query as CFDictionary,nil)==errSecSuccess}
    static func read()throws->String {
        var lookup=query
        lookup[kSecReturnData as String]=true
        var result:CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary,&result)==errSecSuccess,
              let data=result as? Data,let key=String(data:data,encoding:.utf8) else {
            throw TransferError("Unlock your iPhone and check the API key in Connection.")
        }
        return key
    }
    static func save(_ key:String)throws {
        guard (15...256).contains(key.utf8.count), key.utf8.allSatisfy({(33...126).contains($0)}) else {
            throw TransferError("Paste the API key only, without spaces or a URL.")
        }
        let values:[String:Any]=[kSecValueData as String:Data(key.utf8),
                               kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status=SecItemUpdate(query as CFDictionary,values as CFDictionary)
        if status==errSecItemNotFound {status=SecItemAdd(query.merging(values){_,new in new} as CFDictionary,nil)}
        guard status==errSecSuccess else {throw TransferError("Couldn’t save the API key to Keychain.")}
    }
    static func remove()throws {
        let status=SecItemDelete(query as CFDictionary)
        guard status==errSecSuccess || status==errSecItemNotFound else {throw TransferError("Couldn’t remove the saved key.")}
    }
}

private struct Connection:View {
    @Environment(\.dismiss) var dismiss
    @Binding var configured:Bool
    @State private var key=""
    @State private var failure=""
    @State private var remove=false
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Link("Get an API key in Google AI Studio",destination:URL(string:"https://aistudio.google.com/apikey")!)
                    SecureField(configured ? "Replacement API key" : "Personal API key",text:$key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().privacySensitive()
                    Button(configured ? "Replace key" : "Save key on this iPhone"){
                        do {
                            try PersonalKey.save(key.trimmingCharacters(in:.whitespacesAndNewlines))
                            key="";configured=true;dismiss()
                        } catch {failure=error.localizedDescription}
                    }.disabled(key.isEmpty)
                    if configured {Button("Remove saved key", role:.destructive){remove=true}}
                    if !failure.isEmpty {Text(failure).foregroundStyle(accent)}
                } header: {Text("Gemini Developer API")} footer:{
                    Text("FilmShelf stores the key in this iPhone’s Keychain. Only Generate sends a request to Google. Your API project’s usage limits and charges apply. Saving a key doesn’t verify it.")
                }
                Section("Using the Gemini app?"){
                    Text("Use Copy & open Gemini to work with your existing Google account. Only automatic calls inside FilmShelf use the optional API connection.")
                    Text("Model · \(Gemini.model)").font(.footnote.monospaced())
                }
            }.navigationTitle("Connection").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction){Button("Close"){dismiss()}}}
            .confirmationDialog("Remove the Gemini key from FilmShelf?",isPresented:$remove) {
                Button("Remove key",role:.destructive) {
                    do {try PersonalKey.remove();key="";configured=false;dismiss()}
                    catch {failure=error.localizedDescription}
                }
            }
        }
    }
}

struct Studio:View {
    @EnvironmentObject var lib:Library
    @Environment(\.openURL) private var openURL
    @State private var configured=false
    @State private var settings=false
    @State private var brief=""
    @State private var json=""
    @State private var output:GeneratedRecipe?
    @State private var previous:Recipe?
    @State private var failure=""
    @State private var copied=false
    @State private var chat:RecipeChat = .gemini
    @State private var job:Task<Void,Never>?
    @State private var requestID=UUID()
    @State private var paste=false
    @State private var photo:StudioImage?
    @State private var loadingPhoto=false
    @State private var includeImage=false
    @State private var confirmUpload=false
    private var sendsImage:Bool {includeImage && photo != nil}
    @FocusState private var typing:Bool
    private let ideas = [
        ("Golden hour","Golden-hour portraits with warm skin tones, soft contrast and fine grain."),
        ("Neon","Rainy city streets at night, glowing neon, deep shadows and cool blues."),
        ("B&W","Black-and-white street photography in hard sun with rich shadows and visible grain.")
    ]
    private var description:String {brief.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var busy:Bool {job != nil}
    private var handoffDescription:String {
        if description.isEmpty,photo != nil {
            return "Use the image I attach in this chat. Transcribe the visible recipe, or approximate the look of the photo. Explain any uncertain settings in notes."
        }
        return description
    }
    private var instruction:String {Gemini.refine(handoffDescription,previous:previous)}
    private func copyPrompt(open destination:RecipeChat? = nil) {
        UIPasteboard.general.setItems([["public.utf8-plain-text":Gemini.prompt(instruction)]],
                                      options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(600)])
        copied=true
        typing=false
        failure=""
        if let destination {
            chat=destination
            output=nil
            paste=true
            openURL(destination.url) { accepted in
                if !accepted {failure="Prompt copied. Open \(destination.rawValue) and paste it there."}
            }
        }
    }
    private func preview(_ value:String) {
        do {output=try Gemini.draft(value,source:chat);failure="";paste=false}
        catch {output=nil;failure=error.localizedDescription}
    }
    var body:some View {
        NavigationStack {
            ScrollViewReader { reader in
                List {
                    Section {
                        if let previous {
                            HStack {
                                Label("Refining \(previous.name)",systemImage:"arrow.triangle.2.circlepath")
                                Spacer()
                                Button("Start fresh"){self.previous=nil;brief="";output=nil}.buttonStyle(.borderless)
                            }.disabled(busy)
                        }
                        TextField(previous == nil ? "Describe the light, colors and mood…" : "What should change? Try softer shadows…",text:$brief,axis:.vertical)
                            .lineLimit(3...8).focused($typing).disabled(busy).accessibilityIdentifier("studio.description").id("description")
                        HStack {
                            ForEach(ideas,id:\.0) { idea in
                                Button(idea.0) { brief=idea.1;typing=false }.buttonStyle(.bordered).font(.subheadline)
                            }
                        }.disabled(busy)
                        if busy {
                            HStack {ProgressView();Text("Creating recipe…");Spacer();Button("Cancel"){cancel()}.buttonStyle(.borderless)}
                        } else if configured {
                            Button(sendsImage ? "Generate with image" : "Generate with Gemini",systemImage:"sparkles") {
                                if sendsImage {confirmUpload=true} else {generate()}
                            }.disabled(loadingPhoto || (description.isEmpty && !sendsImage) || instruction.count>2000)
                        }
                    } header: {Text("Fujifilm X100VI")} footer:{
                        if instruction.count>2000 {Text("Keep the description and previous settings under 2,000 characters.").foregroundStyle(accent)}
                        else if configured {Text(sendsImage ? "Google will receive the image and description after you confirm. API charges may apply." : "Generate sends the description, any previous settings and the recipe format to Google. API charges may apply.")}
                    }
                    Section {
                        ForEach(RecipeChat.allCases,id:\.self) { destination in
                            Button("Copy & open \(destination.rawValue)",systemImage:"arrow.up.right.square") {
                                copyPrompt(open:destination)
                            }
                        }
                    } header:{Text("Use your chat app")} footer:{
                        Text(photo == nil ? "Paste the prompt in your chat, then bring its JSON reply back here." : "Only text is copied. Attach the photo yourself in the chat, then bring its JSON reply back here.")
                    }.disabled(busy || handoffDescription.isEmpty || instruction.count>2000 || loadingPhoto)
                    PhotoInput(photo:$photo,loading:$loadingPhoto,includeImage:$includeImage,configured:configured){text in
                        brief=text
                        reader.scrollTo("description",anchor:.top)
                    }.disabled(busy)
                    if !failure.isEmpty {Section {Label(failure,systemImage:"exclamationmark.triangle").foregroundStyle(accent)}.id("notice")}
                    if let output {
                        Section("Recipe preview") {
                            Text(output.recipe.name).font(.system(.title2,design:.serif,weight:.bold))
                            if !output.defaults.isEmpty {
                                Text("Starter values used for \(output.defaults.joined(separator:", ")).").font(.footnote).foregroundStyle(.secondary)
                            }
                            Button("Review and save",systemImage:"slider.horizontal.3"){lib.draft=output.recipe}
                            Button("Refine this look",systemImage:"text.bubble"){
                                previous=output.recipe
                                self.output=nil;json="";brief="";paste=false;copied=false
                                photo=nil;includeImage=false
                                reader.scrollTo("description",anchor:.top)
                                typing=true
                            }
                            DisclosureGroup("Recipe JSON") {
                                Text(output.json).font(.caption.monospaced()).textSelection(.enabled)
                                ShareLink(item:output.json){Label("Share JSON",systemImage:"square.and.arrow.up")}
                            }
                            ForEach(Recipe.fields,id:\.self){field in
                                if let value=output.recipe.values[field] { LabeledContent(field,value:value).font(.subheadline) }
                            }
                            if let notes=output.recipe.notes {Text(notes).font(.subheadline)}
                        }.id("preview")
                    }
                    Section {
                        Button(copied ? "Prompt copied" : "Copy prompt",systemImage:"doc.on.doc"){
                            copyPrompt()
                        }.disabled(handoffDescription.isEmpty || instruction.count>2000)
                        HStack {
                            Text("\(chat.rawValue) reply")
                            Spacer()
                            PasteButton(payloadType:String.self) { replies in
                                if let value=replies.first {preview(value)}
                            }.accessibilityLabel("Paste and preview \(chat.rawValue) reply")
                        }
                        DisclosureGroup("Paste \(chat.rawValue) JSON",isExpanded:$paste) {
                            TextField("Paste one recipe object",text:$json,axis:.vertical)
                                .lineLimit(3...6).autocorrectionDisabled().textInputAutocapitalization(.never)
                                .accessibilityIdentifier("studio.json")
                            Button("Preview JSON"){preview(json)}.disabled(json.isEmpty)
                            Button("Load example JSON"){
                                if let url=Bundle.main.url(forResource:"Example",withExtension:"json"),
                                   let sample=try? String(contentsOf:url,encoding:.utf8){json=sample}
                            }
                        }
                    } header:{Text("Review a reply")} footer:{Text("Paste checks the copied reply on this iPhone. You can also expand the text field to edit JSON before previewing.")}
                    .disabled(busy)
                    if previous != nil || !brief.isEmpty || !json.isEmpty || output != nil || photo != nil {
                        Button("Clear draft"){previous=nil;brief="";json="";output=nil;failure="";paste=false;photo=nil;includeImage=false;chat = .gemini;copied=false}.disabled(busy || loadingPhoto)
                    }
                }
                .scrollDismissesKeyboard(.interactively).scrollContentBackground(.hidden).background(paper)
                .onChange(of:output?.recipe.id){_,id in
                    if id != nil {withAnimation{reader.scrollTo("preview",anchor:.top)}}
                }
                .onChange(of:failure){_,message in
                    if !message.isEmpty {withAnimation{reader.scrollTo("notice",anchor:.center)}}
                }
            }
            .navigationTitle("Gemini")
            .toolbar {
                ToolbarItem(placement:.topBarTrailing){
                    Button(configured ? "Connection" : "Optional API",systemImage:configured ? "key.fill":"gearshape"){settings=true}.disabled(busy)
                }
                ToolbarItemGroup(placement:.keyboard){Spacer();Button("Done"){typing=false}}
            }
            .sheet(isPresented:$settings){Connection(configured:$configured)}
            .confirmationDialog("Send this image to Google Gemini?",isPresented:$confirmUpload,titleVisibility:.visible) {
                Button("Send image and generate"){generate()}
            } message:{ Text("The entire visible image, including text in the background, will be sent with your description. Remove sensitive content first.") }
            .onAppear{configured=PersonalKey.exists}
            .onChange(of:brief){_,_ in copied=false;output=nil;failure=""}
            .onChange(of:json){_,_ in output=nil;failure=""}
            .onChange(of:includeImage){_,_ in output=nil;failure=""}
            .onDisappear{cancel()}
        }
    }
    private func cancel(){
        requestID=UUID();job?.cancel();job=nil
    }
    private func generate(){
        guard !busy else {return}
        typing=false;failure="";output=nil
        let id=UUID()
        requestID=id
        let text=Gemini.refine(description,previous:previous)
        let image=sendsImage ? photo?.jpeg : nil
        job=Task { @MainActor in
            defer {if id==requestID {job=nil}}
            do {
                let response=try await Gemini.generate(text,key:PersonalKey.read(),image:image)
                guard !Task.isCancelled,id==requestID else {return}
                output=response
            } catch {
                guard !Task.isCancelled,id==requestID else {return}
                failure=(error as? TransferError)?.localizedDescription ?? "Couldn’t reach Gemini. Check your connection or try again."
            }
        }
    }
}
