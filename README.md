# FilmShelf

Open FilmShelf.xcodeproj in Xcode. Select the FilmShelf scheme, your Apple development team and your iPhone. This app targets iOS 17 and later. The production of a development-signed build does not publish an app.

For a local signing override, create `Local.xcconfig` beside `FilmShelf.xcconfig` with your own `DEVELOPMENT_TEAM` and a unique `PRODUCT_BUNDLE_IDENTIFIER`. Git ignores this file.

## Quick start

1. Open My shelf → New recipe. Give the recipe a name, change any starter values you want and save it. Use the half-circle button for System, Light or Dark appearance.
2. Use My shelf → Import to paste settings, a public HTTPS recipe article, JSON or CSV. Choose a file or copy the AI instructions. Generated text is a draft. Check the preview before saving. Static English-language pages work best. Paste captions directly for sign-in pages.
3. Use the Library filters and tap a recipe. Tap a photo to swipe through its gallery. The catalog is local. Loading photos and opening articles contacts the original hosts and needs a network connection.
4. Select Send to camera from a saved recipe. Set the X100VI to USB RAW CONV./BACKUP RESTORE and attach it with a USB-C data cable. Select a spare, already configured stills slot, read it and review the changes. Only confirm when ready to overwrite those values.

**Experimental USB support.** The protocol has only been tested here with simulated camera responses. Make a separate X Acquire backup first. A loss of power or a rejected field can leave a partial transfer. Recovery is manual. The Camera tab shows the latest original values and can export that snapshot. This is a partial settings record, not an X Acquire backup. No firmware is installed. After transfer, disconnect and reselect the slot to confirm persistence.

## Format

JSON is recommended. See [the prompt](FilmShelf/AI-Prompt.txt), [v1 schema](FilmShelf/Recipe.schema.json), [JSON example](FilmShelf/Example.json) and [CSV example](FilmShelf/Example.csv). Use one object or an array of 1–100. CSV uses the same keys and a header row. Quote any field containing a comma. Files are UTF-8 up to 1 MB. Only name is required. Omitted settings use FilmShelf starter values, which can replace existing values on the camera. Clear unwanted fields in the editor and check the final diff before sending. ISO, exposure compensation, image quality, aspect ratio and toning are manual notes. Recipes with alternative values or multiple exposures require review.

## Local checks

From the project folder with Xcode selected, run

```sh
xcrun swiftc FilmShelf/Recipe.swift FilmShelf/Bank.swift FilmShelf/Session.swift FilmShelf/Format.swift Tests/Checks.swift -o /tmp/filmshelf-tests
/tmp/filmshelf-tests
```

Tools/format.py regenerates the schema and templates. Tools/collect.py --pages caches the public index and articles under /private/tmp/filmshelf. Tools/build_library.py normalizes the settings and links photos. The variant map is tied to the original index order. Review it before rebuilding from a changed index.

## Attribution

The private library is based on [Fuji X Weekly’s X-Trans IV index](https://fujixweekly.com/fujifilm-x-trans-iv-recipes/). Each entry includes a link to its article. Photos remain hosted online and belong to their respective creators. FilmShelf is independent of Fuji X Weekly and Fujifilm.

USB settings and procedures were adapted into Swift from community findings in [zgrimz’s Fujifilm PTP reference](https://github.com/zgrimz/fujifilm-ptp-reference) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), with additional context from [FilmKit](https://github.com/eggricesoy/filmkit). See [the roadmap](TODO.md) for limitations and follow-up work.
