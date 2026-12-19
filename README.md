# FilmShelf

[![FilmShelf CI](https://github.com/tbiraj8/FilmShelf/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tbiraj8/FilmShelf/actions/workflows/ci.yml)

FilmShelf is an iPhone app for collecting, editing and previewing Fujifilm recipes. Browse 205 recipes, scan a screenshot on your device, or describe a look in the Gemini tab. Review settings before trying an experimental USB transfer to an X100VI.

## Install on your iPhone

You'll need a Mac with a recent version of Xcode that supports your iPhone's iOS version, an iPhone running iOS 17 or later, a data cable and an Apple Account. A free Apple Account works for personal testing. You can browse the library and create recipes without a camera, a Gemini key or a paid developer membership.

### 1. Get the project

Install [Xcode](https://developer.apple.com/xcode/), open it once and finish installing the iOS components. In Terminal, run

```sh
git clone https://github.com/tbiraj8/FilmShelf.git
cd FilmShelf
open FilmShelf.xcodeproj
```

Alternatively, choose **Code → Download ZIP** on GitHub, unzip it and open **FilmShelf.xcodeproj**. The separate `Package.swift` runs the model tests on a Mac. The Xcode project contains the iPhone app.

### 2. Connect the phone

1. In **Xcode → Settings → Apple Accounts** (called **Accounts** in some versions), sign in with your Apple Account.
2. Connect your unlocked iPhone to the Mac. If asked, tap **Trust** on the phone and enter your passcode. Select the phone as the run destination beside the **FilmShelf** scheme.
3. On the iPhone, open **Settings → Privacy & Security → Developer Mode**. Turn it on, restart and confirm when prompted. If the option is missing, start pairing with Xcode first. [Apple's Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) explains the security implications.

### 3. Sign your copy and run it

1. Click the blue **FilmShelf** project in the navigator. Under **Targets**, choose **FilmShelf → Signing & Capabilities**.
2. Enable **Automatically manage signing**. Choose your team, usually **Your Name (Personal Team)**.
3. Change **Bundle Identifier** to a unique value, such as `com.yourhandle.filmshelf`. Replace `yourhandle` with your own identifier. Select the **FilmShelfWidget** target, choose the same team and set its bundle ID to your app ID followed by `.widget`, for example `com.yourhandle.filmshelf.widget`. Keep these values for future installs.
4. Confirm that your iPhone is the selected destination and press **⌘R**. Let Xcode finish preparing the phone, building and installing the app.
5. When FilmShelf opens, try **My shelf → New recipe**. Give it a name, tap **Save** and reopen it. You can now disconnect your iPhone and launch FilmShelf from the Home Screen.

**For contributors** — To keep signing changes out of the shared Xcode project, you can set both values locally before editing Signing & Capabilities. Run `cp -n Local.xcconfig.example Local.xcconfig` in the project folder. Replace both placeholders in `Local.xcconfig` with your unique bundle ID and Apple team ID. The widget inherits the bundle ID with a `.widget` suffix. Git ignores that file. Keep your signing certificates and keys private.

### Troubleshooting and updates

| What you see | What to do |
| --- | --- |
| Xcode can't register the bundle ID | Use a more distinctive bundle ID and confirm your team is selected. |
| The phone is unavailable | Unlock it, check the data cable and pairing, and install the Xcode version and iOS components required by the phone. |
| The phone reports an untrusted developer | In **Settings → General → VPN & Device Management**, verify your own developer account and trust it if prompted. |
| FilmShelf stops opening after a week | [Free Personal Team profiles expire after seven days](https://developer.apple.com/help/account/basics/about-your-developer-account/). Reconnect your phone and press **⌘R** again with the same account and bundle ID. |

To update a Git clone, run `git pull --ff-only` from the project folder and build again. Preserve your local signing settings. Recipes live on the phone, so share a copy of anything important before deleting the app or switching bundle IDs.

## Quick start

1. Open My shelf → New recipe. Give the recipe a name, change any starter values you want and save it. Use the half-circle button for System, Light or Dark appearance.
2. Use My shelf → Import to paste settings, a public HTTPS recipe article, JSON or CSV. Choose a file or copy the AI instructions. Generated text is a draft. Check the preview before saving. Static English-language pages work best. Paste captions directly for sign-in pages.
3. Use the Library filters and tap a recipe. Search multiple terms such as `portra dr400`, sort by name or filter by film simulation. Tap a thumbnail or swipe to preview a photo in place. Use the expand button for full screen. The catalog is local. Loading photos and opening articles contacts the original hosts and needs a network connection.
4. Select Send to camera from a saved recipe. Set the X100VI to USB RAW CONV./BACKUP RESTORE and attach it with a USB-C data cable. Select a spare, already configured stills slot, read it and review the changes. Only confirm when ready to overwrite those values.

## Camera slots and recovery

**Experimental USB support.** Tests use simulated camera responses. Make a separate backup first with [FUJIFILM TETHER APP](https://www.fujifilm-x.com/global/support/compatibility/software/tether-app/) or X Acquire. No firmware is installed. A rejected setting or interruption can leave partial changes.

- Set up C1–C7 as stills banks and select one. In Camera, find the X100VI and tap **Read** on a slot or **Read & back up C1–C7**. Reading temporarily switches the active slot and attempts to restore it. Tap a name to edit a copy. **Save** stores it on the shelf.
- **Review changes** reads the destination again. Check every difference. Only confirm if you intend to change that slot. Before writing, FilmShelf must read and save the supported recipe fields in all seven slots. A failed read or backup stops the transfer.
- Open a dated backup in **Camera** to review and restore one slot at a time. Restore requires matching camera identity, serial and firmware, a fresh preview and confirmation. Unsupported values may require manual recovery. Inactive settings, other camera controls and firmware are outside this backup. Backup exports include the serial number. After writing, disconnect and reselect the slot to verify persistence.

## Recipe tools

Tap the four-square button in **Library** or **My shelf**.

| Tool | How to use it |
| --- | --- |
| What to shoot | Choose weather, time and lighting. **Now** uses the local hour. Recommendations explain their choices. No location or weather service is required. |
| Collections | Create a collection and use the folder button on a recipe to add or remove it. Swipe a collection to delete it while keeping the recipes. |
| Compare recipes | Pick two recipes or open comparison from a recipe. Turn on **Differences only** to highlight changed or missing values. |
| Offline photos | Open a catalog recipe and tap **Save offline** to download its gallery. Pause and resume as needed. Downloads use your current data connection. Removing shared photos affects all recipes that use them. |
| iCloud Drive | Choose the same dedicated private folder in iCloud Drive on each device. FilmShelf uses the Files picker to access just that folder. It merges recipes, stars and collections when connected, on foregrounding and after edits. Use **Sync now** to refresh. Other Files providers use their own storage. |

Sync includes deletions. Independently edited versions can produce a conflict copy. Keep a separate backup of important recipes. API credentials, downloaded images and camera backups are excluded from the shared shelf file. Disconnecting leaves the existing copies in place.

**Original JPEGs** — Go to **My shelf → Import → Extract from Fujifilm JPEG**, or choose a JPEG in Files. FilmShelf reads supported [Fujifilm MakerNotes](https://exiftool.sourceforge.net/TagNames/FujiFilm.html) locally. It leaves unknown values blank for review. Screenshots, edited files and social media downloads often lack these tags. A picture records the settings used for that exposure and may omit the original recipe's automatic choices.

**Home Screen** — After running the app, add the FilmShelf widget from the iPhone widget gallery. The small widget opens Favorites. The medium widget adds Camera and Ideas. These shortcuts only navigate.

## Gemini, ChatGPT, Claude and screenshots

Open the Gemini tab to describe a look or choose an image. Paste accepts a copied image, including a screenshot from the iPhone screenshot menu. For a recipe screenshot, tap **Review detected settings**. Apple Vision reads the text on the device. Check signs, numbers and white balance before saving. Screenshots with multiple recipes or unconventional layouts may require editing.

- **Use a chat app** — Choose **Copy & open Gemini**, **Copy & open ChatGPT** or **Copy & open Claude**. Paste the prompt in the app or browser, attach a reference photo there if needed, then copy the JSON reply. Return to FilmShelf and tap Paste to validate it. Only prompt text is copied. The prompt stays out of the URL. These buttons require no API key.
- **Refine this look** — From the preview, ask for a specific change. The next prompt includes the previous camera settings and your new instructions. Attach the photo again if you want to use it for the revision.
- **Personal Gemini API key** — Open the gear button, add your own [Google AI Studio key](https://aistudio.google.com/apikey) and describe a look. FilmShelf keeps that key in this device’s Keychain. Use Remove saved key to delete it. Never commit a key. This integration is intended for a personal key supplied at runtime. For a publicly distributed service, keep shared developer credentials on a backend.
- **Photo reference** — With a key configured, explicitly turn on Include image, choose Generate with image and confirm. FilmShelf sends a resized JPEG along with your description and the output schema to Google. A look inferred from a scene is an approximation. Consider visible personal details before sending.
- **Review** — Expand Recipe JSON to inspect or share the response. Check any defaulted settings, then select Review and save. Saving a draft does not start a camera transfer.

API requests use Google’s [Interactions API](https://ai.google.dev/gemini-api/docs/interactions) with structured output and storage disabled for the interaction. Google’s data use, billing and quotas still apply. Google manages [Gemini API access](https://ai.google.dev/gemini-api/docs/google-ai-plans) separately from the Gemini app login. The app never needs a key for local OCR, catalog browsing or USB use.

## Format

JSON is recommended. See [the prompt](FilmShelf/AI-Prompt.txt), [v1 schema](FilmShelf/Recipe.schema.json), [JSON example](FilmShelf/Example.json) and [CSV example](FilmShelf/Example.csv). Use one object or an array of 1–100. CSV uses the same keys and a header row. Quote any field containing a comma. Files are UTF-8 up to 1 MB. Only name is required. Omitted settings use FilmShelf starter values, which can replace existing values on the camera. Clear unwanted fields in the editor and check the final diff before sending. ISO, exposure compensation, image quality, aspect ratio and toning are manual notes. Recipes with alternative values or multiple exposures require review.

## Automated checks and builds

[GitHub Actions](https://github.com/tbiraj8/FilmShelf/actions/workflows/ci.yml) runs on pushes, pull requests and manual runs. It scans Git history for secrets, validates the recipe schema and examples, checks generated files, runs Swift tests and the iPhone simulator suite, and builds an unsigned iPhone release archive.

Sign in to GitHub and open a run's **Artifacts** section to download the Xcode test results. Successful push and manual iOS jobs also provide **FilmShelf-simulator.zip** for seven days. Extract it to get `FilmShelf.app`. Start an iPhone in Simulator, then drag the app onto it. For a physical iPhone, [build and sign your own copy](#install-on-your-iphone).

The unsigned archive checks the release build. TestFlight distribution remains disabled. See the [release checklist](TODO.md#testflight) for the remaining setup.

## Local checks

From the project folder on macOS 14 or later with Xcode selected, run the unit tests without signing or connecting an iPhone.

```sh
xcrun swift test
```

The Swift package uses the same model code, catalog and XCTest files as the iOS app. It checks recipe parsing, Gemini request and reply handling, library persistence and recovery, and simulated camera operations.

Run the additional catalog, template and simulated transfer checks from the same folder.

```sh
xcrun swiftc FilmShelf/Recipe.swift FilmShelf/Bank.swift FilmShelf/Session.swift FilmShelf/Format.swift FilmShelf/Gemini.swift Tests/Checks.swift -o /tmp/filmshelf-tests
/tmp/filmshelf-tests
```

For the full suite, open `FilmShelf.xcodeproj`, choose the FilmShelf scheme and an unlocked iPhone or iOS simulator, then run **Product → Test**. To run just the end-to-end test, select `RecipeFlowTests` in the Test navigator.

The end-to-end test creates a recipe, changes its simulation, verifies the saved values after relaunches and confirms deletion after a final restart. It uses a unique temporary shelf in Debug. The other UI tests use an in-memory shelf. Screenshot tests use a generated sample. These tests require neither Gemini credentials nor an attached camera.

The optional Playwright smoke test opens six public article pages in headless Chrome and checks a sample of photo downloads. With Node.js and Chrome installed, run it from the project directory.

```sh
qa_dir=$(mktemp -d)
npm install --prefix "$qa_dir" --ignore-scripts playwright@1.66.1
NODE_PATH="$qa_dir/node_modules" node Tests/Gallery.cjs
```

Tools/format.py regenerates the schema and templates. Tools/collect.py --pages caches the public index and articles under /private/tmp/filmshelf. Tools/build_library.py normalizes the settings and links photos. The variant map is tied to the original index order. Review it before rebuilding from a changed index.

## Attribution

The bundled catalog is based on [Fuji X Weekly’s X-Trans IV index](https://fujixweekly.com/fujifilm-x-trans-iv-recipes/). Each entry includes a link to its article. Photos remain hosted online and belong to their respective creators. FilmShelf is independent of Fuji X Weekly and Fujifilm.

USB settings and procedures were adapted into Swift from community findings in [zgrimz’s Fujifilm PTP reference](https://github.com/zgrimz/fujifilm-ptp-reference) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), with additional context from [FilmKit](https://github.com/eggricesoy/filmkit). See [the roadmap](TODO.md) for limitations and follow-up work.
