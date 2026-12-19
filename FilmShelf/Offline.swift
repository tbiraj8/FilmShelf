import SwiftUI
import CryptoKit
import ImageIO

@MainActor final class OfflineStore: ObservableObject {
    private let folder:URL
    @Published private(set) var files:Set<String>=[]
    @Published var downloading:String?
    @Published var message=""
    private var job:Task<Void,Never>?

    init(folder:URL=URL.applicationSupportDirectory.appending(path:"SavedPhotos",directoryHint:.isDirectory)) {
        self.folder=folder
        files=Set((try? FileManager.default.contentsOfDirectory(atPath:folder.path)) ?? [])
    }
    private func key(_ link:String) -> String {
        SHA256.hash(data:Data(link.utf8)).map{String(format:"%02x",$0)}.joined()
    }
    func local(_ link:String) -> URL? {
        let name=key(link)
        return files.contains(name) ? folder.appending(path:name) : nil
    }
    func count(_ r:Recipe) -> Int { (r.photos ?? []).filter{local($0) != nil}.count }
    func cancel(){job?.cancel()}
    func storeDownload(_ file:URL, for link:String) throws {
        guard let size=try file.resourceValues(forKeys:[.fileSizeKey]).fileSize,size<=25_000_000,
              let source=CGImageSourceCreateWithURL(file as CFURL,nil),
              CGImageSourceGetStatus(source) == .statusComplete,CGImageSourceGetCount(source)>0 else {
            throw TransferError("The download is not a supported photo.")
        }
        let name=key(link)
        try FileManager.default.moveItem(at:file,to:folder.appending(path:name))
        files.insert(name)
    }
    func remove(_ r:Recipe) {
        for link in r.photos ?? [] {
            guard let url=local(link) else {continue}
            do {try FileManager.default.removeItem(at:url);files.remove(url.lastPathComponent)}
            catch {message=error.localizedDescription}
        }
    }
    func save(_ r:Recipe) {
        guard downloading==nil else {return}
        downloading=r.id
        message=""
        job=Task {
            defer {downloading=nil;job=nil}
            do {
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                var directory=folder, attributes=URLResourceValues()
                attributes.isExcludedFromBackup=true
                try directory.setResourceValues(attributes)
                var failed=0
                for link in r.photos ?? [] where local(link)==nil {
                    try Task.checkCancellation()
                    guard let url=URL(string:link),url.scheme=="https" else {failed+=1;continue}
                    do {
                        let (tmp,response)=try await URLSession.shared.download(from:url)
                        guard let http=response as? HTTPURLResponse,(200...299).contains(http.statusCode),
                              http.url?.scheme=="https" else {failed+=1;continue}
                        try Task.checkCancellation()
                        try storeDownload(tmp,for:link)
                    } catch {try Task.checkCancellation();failed+=1}
                }
                if failed>0 {message="\(failed) photos unavailable. Tap download to retry."}
            } catch is CancellationError {message="Download paused."}
            catch {message=error.localizedDescription}
        }
    }
}

struct OfflineControls: View {
    let recipe:Recipe
    @EnvironmentObject var store:OfflineStore
    @State private var confirm=false
    var body:some View {
        let total=recipe.photos?.count ?? 0, saved=store.count(recipe)
        HStack {
            if store.downloading==recipe.id {
                ProgressView(value:Double(saved),total:Double(total))
                Button("Pause"){store.cancel()}
            } else if saved<total {
                Button("Save offline",systemImage:"arrow.down.circle"){store.save(recipe)}.disabled(store.downloading != nil)
            } else {Label("Offline",systemImage:"checkmark.circle")}
            Spacer()
            Text("\(saved)/\(total)").monospacedDigit()
            if saved>0 && store.downloading==nil {
                Button("Remove downloads",systemImage:"trash",role:.destructive){confirm=true}.labelStyle(.iconOnly)
            }
        }.buttonStyle(.borderless).font(.subheadline)
        .confirmationDialog("Remove saved photos? Other recipes using the same images will need a connection.",isPresented:$confirm,titleVisibility:.visible){
            Button("Remove downloads",role:.destructive){store.remove(recipe)}
        }
        if !store.message.isEmpty {Text(store.message).font(.caption)}
    }
}

struct SavedImage<Content:View>:View {
    let url:URL?
    let content:(AsyncImagePhase)->Content
    @EnvironmentObject var store:OfflineStore
    @State private var loaded:UIImage?
    @State private var loadedFile:URL?
    init(url:URL?,@ViewBuilder content:@escaping (AsyncImagePhase)->Content) {
        self.url=url;self.content=content
    }
    var body:some View {
        if let url,let file=store.local(url.absoluteString) {
            Group {
                if let loaded,loadedFile==file {content(.success(Image(uiImage:loaded)))}
                else {content(.empty)}
            }.task(id:file){
                let image=await Task.detached(priority:.utility){UIImage(contentsOfFile:file.path)}.value
                guard !Task.isCancelled else {return}
                if let image {loaded=image;loadedFile=file}
                else {store.remove(Recipe(photos:[url.absoluteString]))}
            }
        } else {AsyncImage(url:url,content:content)}
    }
}
