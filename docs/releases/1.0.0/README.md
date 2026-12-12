# Expense Tracker 1.0.0 release preparation

Status: blocked on physical iPhone unlock for Release walkthrough and video. Chrome submission has not started. Continue independent QA below.

## Candidate

- Bundle ID: `com.stefanbayne.expensetracker`; version `1.0.0`, local build `1` (confirm availability when the new App Store record exists).
- iPhone-only, iOS 18+, USD. Existing app icon retained. Scenic header integrated by implementation agent in `79797e6`.
- Physical device available: iPhone 17 Pro, iOS 27.3 build 24C65. This is the RC build used in earlier project QA; do not describe it as the latest public OS.
- App Store Connect: implementation agent's read-only check found no app record. No upload, submission or public release performed.

## Evidence gate

| Item | Status |
| --- | --- |
| Core tests | 37 tests passed December 12, 2026; `/private/tmp/expense-release-core.log` |
| Swift formatting | Passed before final integration; repeat once source is frozen |
| Version and privacy manifest | Version 1.0.0; UserDefaults reason CA92.1; verified in archive and exported IPA |
| Privacy/support policy | [Privacy](../../privacy-policy.md), [support](../../support.md); public GitHub URLs HTTP 200, anonymously served text matches source |
| In-app policy/support and license | Complete in `751bd08`; bundled resources verified in archive |
| Signed Release build/archive | Archive and App Store distribution IPA export passed; Apple Distribution signature verified; no upload validation yet |
| Physical Release walkthrough | Pending normal Release build; no Debug-only seed/reset flags |
| Reviewer video | Pending physical Release recording, playback and saved attachment |
| Store screenshots | Refreshed 1206 × 2622 medium and 1320 × 2868 large sets, nine each; both UI workflows passed; image audits recorded in QA |
| iPad compatibility | iPad Pro 13-inch simulator / iPadOS 27.0 gallery workflow passed; actual narrow iPhone compatibility viewport captured and inspected; no native iPad target |
| Live EventKit / VoiceOver | Pending; existing writer tests establish neither live grant/denial nor complete accessibility |
| Release commit / remote | Source `9a7264d` on master pushed and remote verified; evidence update follows on the same branch |

## Submission materials

[Listing draft](listing.md). Reviewer notes must identify the exact recorded version/build, physical device and OS, steps and observed result. No account, bank connection or API key is required. Internet is needed for merchant search/map tiles only. Calendar export is optional, write-only and off by default.

## Current Apple references

- [Screenshot requirements](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/): current page requires a medium Dynamic Island display screenshot; 1206 × 2622 is accepted. Large 1320 × 2868 is also supported. Both final layouts are being captured.
- [Privacy details](https://developer.apple.com/app-store/app-privacy-details/): on-device processing is not collection; Apple service collection is Apple's disclosure responsibility.
- [SDK requirements](https://developer.apple.com/support/upcoming-requirements/): check Xcode/SDK metadata in the final archive and validate upload separately.

## Build artifacts

- [Archive and IPA identity/checksums](archive.json).
- Archive: `build/releases/1.0.0/ExpenseTracker-1.0.0-1.xcarchive` (development signed).
- Distribution IPA: `build/releases/1.0.0/distribution/ExpenseTracker.ipa` (Apple Distribution signed; export and strict signature verification passed).
- Final archive was launched from the working tree based on `751bd08`; the exact intended release changes were committed as `9a7264d` while the archive ran. No source modifications occurred during archiving.
- Archive/export logs: `/private/tmp/expense-release-archive.log`, `/private/tmp/expense-release-export.log`.
- `PrivacyInfo.xcprivacy`, `PrivacyPolicy.md`, `Support.md`, `Acknowledgments.md`, and assets are packaged.
- Core suite: 37 tests passed. Final Swift format lint passed. The pinned CalendarKit revision has no package dependencies and no scanned required-reason API usage; DateToolsSwift is not resolved or embedded. CalendarKit MIT notice is bundled.

## Screenshot audit

[Media folder](screenshots). All nine images reviewed by implementation agent: safe areas, header composition, labels, sample data and map attribution pass. Suggested store order: Activity, Add expense, Calendar, Budgets, Insights, Places, Bills. Keep Settings and Introduction as supporting QA. Activity has its transaction list below the fold; Bills history continues below the viewport.

## Physical device blocker

CoreDevice reports `Locked` when launching the normal app; capture times out. No physical Release walkthrough or video has been claimed. Stefan has been asked to unlock the iPhone and keep it connected. Inspect the existing normal ledger before recording, since its contents are unknown. Preserve any personal ledger. Use the normal Release candidate for reviewer evidence; Debug gallery media is separately labeled.

Archive and distribution files are preserved under the ignored local `build/releases/1.0.0/` directory; they are not committed to Git.
