# FilmShelf

FilmShelf is an iPhone app for collecting, editing and previewing Fujifilm recipes. Browse 205 recipes, scan a screenshot on your device, or describe a look in the Gemini tab. Review settings before trying an experimental USB transfer to an X100VI.

## Install from source

Open `FilmShelf.xcodeproj` in Xcode. Select the FilmShelf scheme, your Apple development team and an iPhone running iOS 17 or later. Build and run on the phone.

For a local signing override, create `Local.xcconfig` beside `FilmShelf.xcconfig` with your own `DEVELOPMENT_TEAM` and a unique `PRODUCT_BUNDLE_IDENTIFIER`. Git ignores this file.

## Quick start

1. Open My shelf → New recipe. Give the recipe a name, change any starter values you want and save it. Use the half-circle button for System, Light or Dark appearance.
2. Use My shelf → Import to paste settings, a public HTTPS recipe article, JSON or CSV. Choose a file or copy the AI instructions. Generated text is a draft. Check the preview before saving. Static English-language pages work best. Paste captions directly for sign-in pages.
3. Use the Library filters and tap a recipe. Search multiple terms such as `portra dr400`, sort by name or filter by film simulation. Tap a thumbnail or swipe to preview a photo in place. Use the expand button for full screen. The catalog is local. Loading photos and opening articles contacts the original hosts and needs a network connection.
4. Select Send to camera from a saved recipe. Set the X100VI to USB RAW CONV./BACKUP RESTORE and attach it with a USB-C data cable. Select a spare, already configured stills slot, read it and review the changes. Only confirm when ready to overwrite those values.

**Experimental USB support.** The protocol has only been tested here with simulated camera responses. Make a separate backup first with [FUJIFILM TETHER APP](https://www.fujifilm-x.com/global/support/compatibility/software/tether-app/) or X Acquire. A loss of power or a rejected field can leave a partial transfer. Recovery is manual. The Camera tab shows the latest original values and can export that snapshot. This snapshot contains only the slot fields FilmShelf reads. No firmware is installed. After transfer, disconnect and reselect the slot to confirm persistence.

## Gemini and screenshots

Open the Gemini tab to describe a look or choose an image. Paste accepts a copied image, including a screenshot from the iPhone screenshot menu. For a recipe screenshot, tap **Review detected settings**. Apple Vision reads the text on the device. Check signs, numbers and white balance before saving. Screenshots with multiple recipes or unconventional layouts may require editing.

- **Gemini app or web** — The default workflow needs no key. Tap Copy & open Gemini, paste the prompt in Gemini and copy the reply. Back in FilmShelf, tap Paste beside Gemini reply to validate it. If asked, sign in on Google’s own screen. The prompt contains text only. To use a screenshot, attach it in Gemini yourself or select Use text in description first.
- **Personal Gemini API key** — Open the gear button, add your own [Google AI Studio key](https://aistudio.google.com/apikey) and describe a look. FilmShelf keeps that key in this device’s Keychain. Use Remove saved key to delete it. Never commit a key. This integration is intended for a personal key supplied at runtime. For a publicly distributed service, keep shared developer credentials on a backend.
- **Photo reference** — With a key configured, explicitly turn on Include image, choose Generate with image and confirm. FilmShelf sends a resized JPEG along with your description and the output schema to Google. A look inferred from a scene is an approximation. Consider visible personal details before sending.
- **Review** — Expand Recipe JSON to inspect or share the response. Check any defaulted settings, then select Review and save. Saving a draft does not start a camera transfer.

API requests use Google’s [Interactions API](https://ai.google.dev/gemini-api/docs/interactions) with structured output and storage disabled for the interaction. Google’s data use, billing and quotas still apply. Google manages [Gemini API access](https://ai.google.dev/gemini-api/docs/google-ai-plans) separately from the Gemini app login. The app never needs a key for local OCR, catalog browsing or USB use.

## Format

JSON is recommended. See [the prompt](FilmShelf/AI-Prompt.txt), [v1 schema](FilmShelf/Recipe.schema.json), [JSON example](FilmShelf/Example.json) and [CSV example](FilmShelf/Example.csv). Use one object or an array of 1–100. CSV uses the same keys and a header row. Quote any field containing a comma. Files are UTF-8 up to 1 MB. Only name is required. Omitted settings use FilmShelf starter values, which can replace existing values on the camera. Clear unwanted fields in the editor and check the final diff before sending. ISO, exposure compensation, image quality, aspect ratio and toning are manual notes. Recipes with alternative values or multiple exposures require review.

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
