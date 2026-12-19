import SwiftUI
import PhotosUI
import Vision
import ImageIO
import UniformTypeIdentifiers

struct StudioImage: Sendable {
    let jpeg: Data
    let text: String

    static func prepare(_ data:Data) throws -> StudioImage {
        guard data.count<=50_000_000,
              let source=CGImageSourceCreateWithData(data as CFData,nil) else {throw TransferError("Choose an image under 50 MB.")}
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
                                    kCGImageSourceCreateThumbnailWithTransform:true,
                                    kCGImageSourceThumbnailMaxPixelSize:2400]
        guard let cg=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary),
              let jpeg=UIImage(cgImage:cg).jpegData(compressionQuality:0.9) else {throw TransferError("Couldn’t open the image. Try a screenshot or JPEG.")}
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection=false
        request.recognitionLanguages=["en-US"]
        // Image-only requests should still work if Vision finds no text.
        try? VNImageRequestHandler(cgImage:cg,options:[:]).perform([request])
        let lines=(request.results ?? []).compactMap{ observation -> (CGRect,String)? in
            guard let candidate=observation.topCandidates(1).first else {return nil}
            return (observation.boundingBox,candidate.string)
        }.sorted{$0.0.midY > $1.0.midY}
        var rows=[[(CGRect,String)]]()
        // Rejoin labels and values in two-column screenshots.
        for line in lines {
            if let anchor=rows.last?.first?.0,abs(anchor.midY-line.0.midY)<min(anchor.height,line.0.height)*0.5 {
                rows[rows.count-1].append(line)
            } else {rows.append([line])}
        }
        let text=rows.map{ row in row.sorted{$0.0.minX<$1.0.minX}.map{$0.1}.joined(separator:" ") }.joined(separator:"\n")
        return StudioImage(jpeg:jpeg,text:text)
    }
}

struct PhotoInput: View {
    @Binding var photo: StudioImage?
    @Binding var loading: Bool
    @Binding var includeImage: Bool
    let configured: Bool
    let useText: (String)->Void
    @EnvironmentObject var lib: Library
    @State private var selection: PhotosPickerItem?
    @State private var error=""
    @State private var recognized=""
    @State private var showText=false
    @State private var parsed=[Recipe]()
    @State private var showPreview=false
    @State private var loadTask:Task<Void,Never>?

    private func load(_ bytes:@escaping ()async throws->Data?) {
        loadTask?.cancel()
        loading=true;error="";includeImage=false;photo=nil;parsed=[];recognized=""
        loadTask=Task { @MainActor in
            defer {if !Task.isCancelled {loading=false;selection=nil}}
            do {
                guard let data=try await bytes() else {throw TransferError("No image found.")}
                let result=try await Task.detached(priority:.userInitiated){ try StudioImage.prepare(data) }.value
                try Task.checkCancellation()
                recognized=result.text
                photo=result
            } catch {
                if !Task.isCancelled {self.error="Couldn’t load that photo. Try a JPEG or a screenshot under 50 MB."}
            }
        }
    }
    private func review(){
        error=""
        parsed=RecipeImport.parse(recognized).filter{!$0.values.isEmpty}
        if parsed.count==1 {lib.draft=parsed[0]}
        else if parsed.isEmpty {error="No recipe settings recognized. Edit the text or describe the look instead."}
    }

    var body:some View {
        Section {
            HStack {
                PhotosPicker(selection:$selection,matching:.images) {
                    Label("Choose photo",systemImage:"photo")
                }.buttonStyle(.borderless)
                Spacer()
                PasteButton(supportedContentTypes:[.image]) { providers in
                    guard let provider=providers.first,
                          let type=provider.registeredTypeIdentifiers.first(where:{UTType($0)?.conforms(to:.image)==true}) else {
                        error="Copy an image or screenshot first."
                        return
                    }
                    load {
                        await withCheckedContinuation { continuation in
                            provider.loadDataRepresentation(forTypeIdentifier:type) { data,_ in
                                continuation.resume(returning:data)
                            }
                        }
                    }
                }.labelStyle(.titleAndIcon).accessibilityLabel("Paste image")
            }.disabled(loading)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-FilmShelfUITest") {
                Button("Test screenshot"){
                    let data=UIGraphicsImageRenderer(size:CGSize(width:650,height:400)).jpegData(withCompressionQuality:1){ context in
                        UIColor.white.setFill(); context.fill(CGRect(x:0,y:0,width:650,height:400))
                        for (i,line) in ["Name: Sample Film","Film Simulation: Classic Chrome","Color: +2","Shadow: -1"].enumerated() {
                            (line as NSString).draw(at:CGPoint(x:30,y:30+CGFloat(i)*78),withAttributes:[.font:UIFont.systemFont(ofSize:33),.foregroundColor:UIColor.black])
                        }
                    }
                    load{data}
                }
            }
            #endif
            if loading { ProgressView("Reading image on this iPhone…") }
            if let photo,let image=UIImage(data:photo.jpeg) {
                Button {showPreview=true} label:{
                    Image(uiImage:image).resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:175)
                }.buttonStyle(.plain).accessibilityLabel("Preview attached photo")
                    .sheet(isPresented:$showPreview){
                        NavigationStack {
                            Image(uiImage:image).resizable().scaledToFit()
                                .toolbar { Button("Done"){showPreview=false} }
                        }
                    }
                if !photo.text.isEmpty {
                    DisclosureGroup("Recognized text",isExpanded:$showText) {
                        TextField("Recipe settings",text:$recognized,axis:.vertical).lineLimit(3...12)
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                        Button("Use text in description") {useText(recognized)}
                    }
                    Button("Review detected settings",systemImage:"text.viewfinder"){review()}
                    if parsed.count>1 {
                        ForEach(parsed){ recipe in Button(recipe.name){lib.draft=recipe} }
                    }
                } else {
                    Text("No readable text found. You can still use this photo as a visual reference.").font(.footnote)
                }
                if configured {
                    Toggle("Include image with Gemini request",isOn:$includeImage)
                }
                Button("Remove image",role:.destructive){
                    self.photo=nil;includeImage=false;recognized="";parsed=[];showText=false;error=""
                }
            }
            if !error.isEmpty {Text(error).foregroundStyle(accent)}
        } header:{ Text("Photo or screenshot") } footer:{
            Text("Choose a photo or paste a copied screenshot. Text recognition runs locally. Review the values before saving. Photos stay on this device unless you explicitly send one to Google.")
        }
        .onChange(of:selection){_,item in
            if let item {load{try await item.loadTransferable(type:Data.self)}}
        }
        .onChange(of:recognized){_,_ in parsed=[];error=""}
        .onChange(of:configured){_,_ in includeImage=false}
    }
}
