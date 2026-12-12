# Release QA evidence

## Completed

- Core: 37 tests in seven suites, December 12, 2026.
- Final first-party Swift-format lint and diff whitespace checks passed.
- Signed archive: version 1.0.0 (1), iOS 27.2 SDK, deployment target iOS 18.0, bundle ID com.stefanbayne.expensetracker, iPhone target family only.
- App Store distribution export and strict codesign verification passed. Upload/processing are separate and have not occurred.
- Large-iPhone simulator gallery: iPhone 17 Pro Max, iOS 26.5, nine screenshots, 1320 × 2868, no alpha. UI workflow passed; all images visually audited.
- Medium-iPhone simulator gallery: iPhone 18 Pro, iOS 27.0. UI workflow passed; nine 1206 × 2622 screenshots exported with no alpha; all nine independently visually audited: no clipped primary controls, overlapping text, personal data or missing map tiles. Normal content below the scroll fold is documented.
- iPad compatibility: iPad Pro 13-inch (M5), iPadOS 27.0 simulator, gallery UI workflow passed. Actual narrow app window captured in `ipad-compatibility/`. Activity shows header, spending, budget, sample ledger rows and navigation within the app window. Earlier home-screen-only captures were discarded as evidence. This establishes the tested compatibility window, not a native iPad interface or all multitasking/orientation combinations.
- Public privacy/support pages returned HTTP 200 anonymously; raw text matched the checked-in source. Policy, support, and CalendarKit MIT notice are also bundled offline.

## Pending before Chrome

The connected physical iPhone 17 Pro is locked. CoreDevice cannot launch the app and capture times out. Unlock and keep connected, then:

1. Inspect normal app storage/screen for personal ledger data; preserve it and avoid exposing it.
2. Install the signed Release build from the matching archive and verify version/build.
3. Start physical screen recording before app launch; run the normal Release walkthrough (no Debug-only seed/reset flags), show a saved expense and persistence after relaunch, then relevant tabs and settings.
4. Stop, inspect/play the recording, remove incidental non-app content and save the final reviewer attachment. Complete notes with actual observations.
5. Check live Calendar permission denial/grant/default-calendar recovery and a VoiceOver pass. Existing writer-unit tests and screenshots do not establish these checks.
6. Refresh physical-device captures after the header and policy changes.

Physical device earlier identified as iPhone 17 Pro on iOS 27.3 RC (24C65). Record the actual installed candidate rather than assuming earlier physical Debug QA establishes Release QA.

Only after this evidence gate, proceed to App Store Connect record creation, upload validation/processing, metadata, privacy/age-rating answers, screenshot and reviewer-video attachments, saved-state verification and submission decisions. No Chrome release workflow has been started by the parent thread.

## Dependency review

CalendarKit pinned revision: `7b3b160cbcf6d06e449d9b10bdcde50d6e17da9e`. The resolved package has no transitive package dependencies; DateToolsSwift is not linked. Its Sources scan found no UserDefaults/CFPreferences, file timestamp, disk-space or system-uptime required-reason API calls. This does not replace Apple's upload validation. The app's local UserDefaults usage is declared with CA92.1.
