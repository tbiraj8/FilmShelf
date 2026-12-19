# Working on FilmShelf

Read [TODO.md](TODO.md) when planning the next feature. Keep the roadmap and README in sync with changes to the app.

## Project layout

- FilmShelf is a SwiftUI iPhone app with an iOS 17 deployment target. The Xcode project discovers source files under FilmShelf, FilmShelfTests and FilmShelfUITests. Keep the model source list in Package.swift in sync for local macOS tests.
- Recipe.swift and Format.swift handle recipe text and structured imports. Keep the schema, examples and Tools/format.py aligned.
- Studio.swift, Gemini.swift and PhotoInput.swift handle the optional Gemini connection and local image recognition. Keep the no-key handoff available. Photos require explicit confirmation before an API upload. Validate generated values before offering a draft.
- Library.swift and Merge.swift track shelf changes. Drive.swift coordinates access to a user-selected folder. Keep credentials, downloads, test shelves and camera backups out of sync. PhotoRecipe.swift parses bounded EXIF metadata. Keep unknown fields blank.
- The FilmShelfWidget extension inherits signing settings from FilmShelf.xcconfig. Its URL routes navigate only. Preserve support for personal signing without iCloud containers or App Groups.
- Bank.swift, Session.swift, BankManager.swift and Camera.swift handle experimental USB transfers to the X100VI. Preserve slot selection checks, the review step, the backup and verification by reading values back. The app must never write to the camera just because a recipe was generated or imported.

## Verification

Run `xcrun swift test` and the standalone Swift checks in README.md. For UI changes, use the FilmShelf scheme and Product → Test on an unlocked test device or simulator. Use the isolated Debug test library and generated images. Only relaunch tests should supply a fresh UUID in `FILMSHELF_TEST_RUN` alongside `-FilmShelfUITest`. Browser tests exercise the hosted article links and image downloads. They cannot drive SwiftUI.

Keep signing overrides in the ignored Local.xcconfig. Keep personal keys, camera backups, device identifiers and test artifacts out of Git. Check the staged changes and scan for secrets before publishing.

The shared workflow lives in .github/workflows/ci.yml. Keep PR jobs read-only and independent of Apple credentials. For format changes, regenerate templates with Tools/format.py, run Tests/validate_recipes.py with the workflow's jsonschema version, and review the generated diff. For workflow changes, run actionlint and verify the hosted run. Simulator builds are for testing. Release signing and TestFlight delivery are tracked in TODO.md.
