# FilmShelf roadmap

Read this first when Biraj asks what to build next. The target is an iPhone connected to a Fujifilm X100VI by USB-C.

## Next discussion — AI and Google

- [ ] **Evaluate Google Sign-In and Gemini.** Planning only until requested. Google Sign-In establishes identity. It does not make the installed Gemini app a local model. Google documents Gemini Nano on AICore. Its supported-device list does not include iPhone. Recheck the current SDK before starting.
- [ ] For private on-device extraction, try Apple's Foundation Models on a supported iPhone with Apple Intelligence enabled. Check model availability at runtime. Use Vision OCR for screenshots and keep manual JSON import as fallback.
- [ ] For Gemini in FilmShelf, evaluate Firebase AI Logic's Swift SDK, App Check and optional Google Sign-In. Review project setup, quotas, billing and precisely which text or images leave the phone. Ask before creating cloud resources or enabling billing. Keep recipe browsing and USB transfer usable offline.
- [ ] Generate a recipe from a look description, pasted text or screenshot. Require the v1 schema and validate with Exchange. Present all defaulted values, unsupported settings and source for user review. Never let AI trigger USB writes automatically.
- [ ] Compare the two paths on the same sample set. Track invalid settings, missing fields, speed, privacy and cost.

Reference links include [Google Sign-In](https://developers.google.com/identity/sign-in/ios/api-access), [Gemini Nano](https://developers.google.com/ml-kit/genai/), [Firebase AI Logic](https://firebase.google.com/docs/ai-logic) and [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels).

## Hardware verification

- [ ] Back up with X Acquire. On the actual camera, record firmware and confirm USB discovery and slot selection. Compare the preview with one existing spare slot. Use no saved-setting writes for this check.
- [ ] With approval, test one controlled change. Verify the result in the camera menu after a restart. Restore and check all slots. Then exercise grain, Kelvin, white balance shifts, DR, clarity and interrupted transfers.
- [ ] Add tested in-app restoration. Current backups support manual recovery. Investigate handling of white balance shifts stored separately for each mode.
- [ ] Review the 91 catalog entries requiring choices before transfer. Preserve ambiguous values for editing. Test monochrome toning and older grain settings.
- [ ] Review image-to-variant matching and network failures. Expired Eterna’s PRO Neg. Std alternate shares the article’s original Eterna gallery. Check attribution and obtain appropriate permissions before any public distribution.

## Current development build

- [x] Native iPhone app with local recipe storage, favorites, editable copies and search.
- [x] 205 entries from 184 public X-Trans IV articles. Filter by color, monochrome and simulation. Load article photos online in swipeable galleries.
- [x] Manual editor with starter values, reset, and System, Light and Dark appearances.
- [x] Paste text or a link, import JSON or CSV from Files, copy the AI prompt, and share templates.
- [x] Experimental C1–C7 transfer path with review, local snapshot, confirmation and readback. Simulated tests only.
- [ ] Inspect all screens on device in both appearance modes. Check editing, persistence, JSON/CSV import and in-app gallery navigation.
