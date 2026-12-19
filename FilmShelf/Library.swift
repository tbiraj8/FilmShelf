import Combine
import Foundation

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
    private let file: URL?
    private nonisolated static var defaultFile: URL? {
        #if DEBUG
        let process = ProcessInfo.processInfo
        if process.arguments.contains("-FilmShelfUITest") {
            // Only a test that needs relaunch persistence gets its own temporary file.
            guard let value = process.environment["FILMSHELF_TEST_RUN"],
                  let run = UUID(uuidString: value) else { return nil }
            return URL.temporaryDirectory.appending(path: "FilmShelf-\(run.uuidString).json")
        }
        #endif
        return URL.documentsDirectory.appending(path: "FilmShelf.json")
    }
    init(file: URL? = Library.defaultFile) {
        self.file = file
        do {
            #if SWIFT_PACKAGE
            let bundle = Bundle.module
            #else
            let bundle = Bundle.main
            #endif
            guard let url = bundle.url(forResource: "Catalog", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            let data = try Data(contentsOf: url)
            catalog = try JSONDecoder().decode([Recipe].self,from:data)
        } catch { catalog = []; problem = error.localizedDescription }
        if let file, FileManager.default.fileExists(atPath:file.path) {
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
            if let file { try JSONEncoder().encode(next).write(to:file,options:.atomic) }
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
