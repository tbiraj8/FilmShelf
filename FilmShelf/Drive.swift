import SwiftUI
import UniformTypeIdentifiers

@MainActor final class DriveSync:ObservableObject {
    private let bookmarkKey="shelfDriveFolder"
    private let previous=URL.applicationSupportDirectory.appending(path:"PreviousShelf.json")
    @Published var busy=false
    @Published var message="Choose a dedicated folder in iCloud Drive on each device."
    @Published private(set) var enabled=false
    private var pending=false
    private var bookmark:Data? {UserDefaults.standard.data(forKey:bookmarkKey)}
    init(){enabled=bookmark != nil}
    func stop() {
        UserDefaults.standard.removeObject(forKey:bookmarkKey)
        try? FileManager.default.removeItem(at:previous)
        enabled=false;message="Sync stopped. Your local and shared copies remain."
    }
    func connect(_ folder:URL,library:Library) throws {
        guard folder.startAccessingSecurityScopedResource() else {throw TransferError("Choose a writable folder in Files.")}
        defer {folder.stopAccessingSecurityScopedResource()}
        let token=try folder.bookmarkData(options:.minimalBookmark,includingResourceValuesForKeys:nil,relativeTo:nil)
        if FileManager.default.fileExists(atPath:previous.path) {try FileManager.default.removeItem(at:previous)}
        UserDefaults.standard.set(token,forKey:bookmarkKey)
        enabled=true
        sync(library)
    }
    func sync(_ library:Library) {
        guard enabled,let token=bookmark,library.canSync else {return}
        if busy {pending=true;return}
        busy=true
        let local=library.mine, base=previous
        Task {
            defer {
                busy=false
                if pending {pending=false;sync(library)}
            }
            do {
                let result=try await Task.detached(priority:.utility) {
                    try Self.exchange(token:token,local:local,previous:base)
                }.value
                let updated=try Library.Personal.merge(local:library.mine,remote:result,base:local)
                if updated != library.mine, !library.update({$0=updated}) {throw TransferError("Could not update this shelf.")}
                try FileManager.default.createDirectory(at:base.deletingLastPathComponent(),withIntermediateDirectories:true)
                try JSONEncoder().encode(result).write(to:base,options:.atomic)
                message="Last synced \(Date().formatted(date:.abbreviated,time:.shortened))"
            } catch {message="Sync paused. "+error.localizedDescription}
        }
    }
    nonisolated private static func exchange(token:Data,local:Library.Personal,previous:URL) throws -> Library.Personal {
        var stale=false
        let folder=try URL(resolvingBookmarkData:token,options:[],relativeTo:nil,bookmarkDataIsStale:&stale)
        guard !stale,folder.startAccessingSecurityScopedResource() else {throw TransferError("Reconnect the iCloud Drive folder.")}
        defer {folder.stopAccessingSecurityScopedResource()}
        return try reconcile(folder:folder,local:local,previous:previous)
    }
    nonisolated static func reconcile(folder:URL,local:Library.Personal,previous:URL) throws -> Library.Personal {
        let shared=folder.appending(path:"FilmShelf-sync-v1.json")
        let manager=FileManager.default
        let base=manager.fileExists(atPath:previous.path) ? try JSONDecoder().decode(Library.Personal.self,from:Data(contentsOf:previous)) : Library.Personal()
        var issue:NSError?
        var result:Result<Library.Personal,Error>?
        NSFileCoordinator().coordinate(writingItemAt:shared,options:[],error:&issue) { url in
            result=Result {
                let merged:Library.Personal
                if manager.fileExists(atPath:url.path) {
                    guard (NSFileVersion.unresolvedConflictVersionsOfItem(at:url) ?? []).isEmpty else {
                        throw TransferError("Resolve conflicting versions in Files before continuing.")
                    }
                    let remote=try JSONDecoder().decode(Library.Personal.self,from:Data(contentsOf:url))
                    merged=try Library.Personal.merge(local:local,remote:remote,base:base)
                    if merged==remote {return merged}
                } else {
                    guard !manager.fileExists(atPath:previous.path) else {throw TransferError("The shared file is missing. Check iCloud Drive before reconnecting.")}
                    merged=local
                }
                try JSONEncoder().encode(merged).write(to:url,options:.atomic)
                return merged
            }
        }
        if let issue {throw issue}
        guard let result else {throw TransferError("Folder unavailable.")}
        return try result.get()
    }
}

struct DriveSettings:View {
    @EnvironmentObject var drive:DriveSync
    @EnvironmentObject var lib:Library
    @State private var choose=false
    var body:some View {
        List {
            Section {
                Label(drive.message,systemImage:"icloud")
                if drive.busy {ProgressView()}
                if drive.enabled {
                    Button("Sync now"){drive.sync(lib)}
                    Button("Disconnect folder",role:.destructive){drive.stop()}
                } else {
                    Button("Choose iCloud Drive folder"){choose=true}
                }
            } footer:{
                Text("Select the same private iCloud Drive folder on each iPhone. Other Files providers use their own storage. FilmShelf merges recipes, favorites and collections on launch, on return and after edits. Deletions sync too. Simultaneous changes can create conflict copies. API keys, offline photos and camera backups stay local.")
            }.disabled(drive.busy)
        }.fileImporter(isPresented:$choose,allowedContentTypes:[.folder]) { result in
            do {try drive.connect(result.get(),library:lib)}
            catch {drive.message=error.localizedDescription}
        }
    }
}
