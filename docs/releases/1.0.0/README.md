# Expense Tracker 1.0.0 release preparation

Status: in progress. Do not start Chrome submission until the evidence checks below are complete.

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
| Version and privacy manifest | Version 1.0.0; UserDefaults reason CA92.1; verify packaged manifest |
| Privacy/support policy | [Privacy](../../privacy-policy.md), [support](../../support.md); public URL verification pending |
| In-app policy/support and license | Implementation agent finishing |
| Signed Release build/archive | In progress; distinguish local signing from upload validation |
| Physical Release walkthrough | Pending normal Release build; no Debug-only seed/reset flags |
| Reviewer video | Pending physical Release recording, playback and saved attachment |
| Store screenshots | Existing 1206 × 2622 physical-device set is stale after header; refresh and capture required large-iPhone slot |
| iPad compatibility | Pending compatibility-view inspection; app does not target native iPad |
| Live EventKit / VoiceOver | Pending; existing writer tests establish neither live grant/denial nor complete accessibility |
| Release commit / remote | Pending final source freeze and evidence commit |

## Submission materials

[Listing draft](listing.md). Reviewer notes must identify the exact recorded version/build, physical device and OS, steps and observed result. No account, bank connection or API key is required. Internet is needed for merchant search/map tiles only. Calendar export is optional, write-only and off by default.

## Current Apple references

- [Screenshot requirements](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/): physical 1206 × 2622 is a medium-display slot; provide the required large-display set as well.
- [Privacy details](https://developer.apple.com/app-store/app-privacy-details/): on-device processing is not collection; Apple service collection is Apple's disclosure responsibility.
- [SDK requirements](https://developer.apple.com/support/upcoming-requirements/): check Xcode/SDK metadata in the final archive and validate upload separately.
