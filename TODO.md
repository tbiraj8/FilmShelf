# FilmShelf roadmap

The target is an iPhone connected to a Fujifilm X100VI by USB-C.

## Gemini and screenshots

- [x] Personal Gemini API integration, on-device Keychain storage, description presets, JSON preview and validation. The Gemini app handoff works without API access.
- [x] Photos picker, image paste, on-device screenshot recognition and explicit opt-in for sending an image to Gemini.
- [ ] Verify a real text prompt and an explicitly confirmed photo request with the owner’s API project. Keep the key on the phone. Confirm model and quota availability.
- [ ] Test diverse screenshots with columns, dark mode, app-specific labels and multiple languages. Check white balance shifts and minus signs.
- [ ] Consider Google Sign-In with Firebase AI Logic and App Check for a distributed app. Evaluate Apple Foundation Models for offline look generation. No cloud infrastructure or billing changes without authorization.

## Hardware verification

- [ ] Back up with X Acquire. On the actual camera, record firmware and confirm USB discovery and slot selection. Compare the preview with one existing spare slot. Use no saved-setting writes for this check.
- [ ] With approval, test one controlled change. Verify the result in the camera menu after a restart. Restore and check all slots. Then exercise grain, Kelvin, white balance shifts, DR, clarity and interrupted transfers.
- [x] Add seven-slot recipe snapshots, per-slot review, read/edit and guarded restore with simulated checks.
- [ ] Verify restore on the original hardware, including mode-specific white balance shifts, unknown values and inactive fields.
- [ ] Review the 91 catalog entries requiring choices before transfer. Preserve ambiguous values for editing. Test monochrome toning and older grain settings.
- [ ] Review image-to-variant matching and network failures. Expired Eterna’s PRO Neg. Std alternate shares the article’s original Eterna gallery. Check attribution and obtain appropriate permissions before distributing a compiled app.

## Build 7 device verification

- [x] Copy and open ChatGPT and Claude, with reply attribution and follow-up refinements.
- [x] Offline photo downloads, side-by-side comparison, personal collections and weather, lighting and time recommendations.
- [x] Original JPEG extraction with EXIF and MakerNote fixtures. Unrecognized fields stay blank.
- [x] Optional Files-based iCloud Drive shelf sync and Home Screen shortcuts to favorites, camera and recommendations.
- [ ] Try real X100VI JPEGs, including monochrome and Kelvin settings. Compare the results to the camera.
- [ ] Test a folder shared between two iPhones with simultaneous offline edits and reconnection. Verify widget links from the Home Screen and saved galleries in airplane mode.

## TestFlight

- [x] Run GitHub Actions on pushes and pull requests. Test the iPhone app in Simulator, prepare a downloadable Simulator build on pushes and verify an unsigned iOS release archive.
- [ ] Confirm catalog distribution permissions, privacy disclosures and Apple Developer Program membership. Register the release bundle ID and create its matching App Store Connect record.
- [ ] Create a protected GitHub environment for releases with approval and branch restrictions. Keep Apple signing credentials and the App Store Connect key exclusive to that environment.
- [ ] Require passing CI for the release commit. Assign a unique build number, archive again with distribution signing, then validate the archive. Start with a manually approved upload to internal TestFlight. Enable automated delivery only after verifying the first installation.

## Current development build

- [x] Native iPhone app with local recipe storage, favorites, editable copies and search.
- [x] 205 entries from 184 public X-Trans IV articles. Filter by color, monochrome and simulation. Load article photos online in swipeable galleries.
- [x] Manual editor with starter values, reset, and System, Light and Dark appearances.
- [x] Paste text or a link, import JSON or CSV from Files, copy the AI prompt, and share templates.
- [x] Experimental C1–C7 transfer path with review, local snapshot, confirmation and readback. Simulated tests only.
- [x] Add native UI coverage for inline preview, full screen, search, editor, imports, Gemini JSON and screenshot recognition.
- [x] Add XCTest unit coverage and an isolated end-to-end recipe creation, editing, persistence and deletion test.
- [ ] Inspect all screens on device in both appearance modes. Check editing, persistence, JSON/CSV import and in-app gallery navigation.
