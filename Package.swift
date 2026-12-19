// swift-tools-version: 5.10
import PackageDescription

// Run the same model tests on a Mac without signing or an iOS runtime.
let package = Package(
    name: "FilmShelf",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(
            name: "FilmShelf",
            path: "FilmShelf",
            exclude: [
                "Assets.xcassets", "Drive.swift", "ShelfTools.swift", "Offline.swift", "BankManager.swift", "Camera.swift", "Editing.swift", "FilmShelf.swift",
                "PhotoInput.swift", "Photos.swift", "Studio.swift", "AI-Prompt.txt",
                "Example.csv", "Example.json", "Recipe.schema.json"
            ],
            sources: ["Suggestions.swift", "Merge.swift", "PhotoRecipe.swift", "Bank.swift", "Format.swift", "Gemini.swift", "Library.swift", "Recipe.swift", "Session.swift"],
            resources: [.copy("Catalog.json")]
        ),
        .testTarget(name: "FilmShelfTests", dependencies: ["FilmShelf"], path: "FilmShelfTests")
    ]
)
