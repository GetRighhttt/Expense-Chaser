# Expense Chaser build 2 follow-up — December 12, 2026

- Source `cff9797`: public rename plus approved penny/train icon, version 1.0.0 build 2. Storage identifiers and schema are unchanged.
- 51 core tests / 9 suites passed after rename (`b65d944`). Build 2 adds only the icon and build number.
- Renamed Release build 1: 2 physical tests passed (main flow/persistence and scanner manual review). Final archived build 2: main-flow walkthrough passed using Xcode screen recording, no test-only seeded/reset flags.
- Physical device: iPhone 17 Pro, iOS 27.3 RC (24C65). Review records remain nonpersonal samples.
- Final archive and local distribution export succeeded. Strict Apple Distribution signature verification passed. Xcode upload of build 2 succeeded. The later [submission check](../submission-check.md) records build 2 selected after reload and Add for Review validation passed.
- Seven medium-size store frames were inspected and uploaded: Activity, Add expense, Calendar, Budgets, Insights, Places, Bills. None contains the previous product name, and their displayed UI is unchanged by the rename/icon revision. Existing Introduction captures show the old name and are not store uploads.
- Current reviewer clip and exact edit ranges: [video notes](../video/README.md). The later [submission check](../submission-check.md) records the private attachment saved and verified after reload.

Current source has a five-second scanner deadline and focused readability cleanup after build 2. On December 13, 55 core tests passed, including deadline recovery, late-result suppression, retry and cancellation; the generic iOS Debug build passed. Physical verification of this later source remains pending.

Earlier feature and device evidence follows; its version/build/source references describe the prior candidate.

# Version 1.0.0 QA record

## Final candidate

Source `c0872e92bc1440784a2bb69e767bcc9d06826adc`, version **1.0.0 (1)**, iPhone-only, iOS 18 minimum. Xcode 27.2 / iOS 27.2 SDK. The Release UI-test configuration explicitly points `UITargetAppPath` and its dependent app at the signed archive, without Debug-only seed/reset flags.

## Automated results

- **51 core tests in 9 suites passed**: `/private/tmp/expense-scanner-core.log`. Includes real Vision OCR on the nonpersonal fixture, prioritizing Total USD 11.87 over subtotal 10.99 and tax 0.88; permission denial/unavailable fallback; cancellation/stale-result protection; no automatic choice among multiple candidates; explicit non-USD rejection.
- **3 final physical Release tests passed, no skips/failures**: `/private/tmp/expense-ready-physical-qa.xcresult`, log `/private/tmp/expense-ready-physical-qa.log`.
- Reviewer flow added **Review coffee D5469584 — $4.99**, confirmed the visible row, terminated/relaunched and confirmed persistence; visited Calendar, Insights, Places and Settings.
- Scanner manual review filled **11.87** into an unsaved New expense draft, left its name empty and cancelled without saving.
- Calendar test showed the live write-only permission prompt, denied access, verified the off/recovery state and Settings link, reset only the app’s Calendar authorization, granted access, saved a unique 1¢ probe without export error, verified local persistence after relaunch, and restored Calendar export **off** in XCTest teardown. Test-owned Calendar copies are independent of ledger records.
- Final formatting and diff whitespace checks passed.

Device: **physical iPhone 17 Pro, iOS 27.3 RC (24C65)**. No simulator, device-mirroring app or Device Hub was used for these physical checks. The normal ledger was initially empty; review records are nonpersonal samples.

## Live camera confirmation

Stefan photographed the supplied [sample receipt](fixtures/review-receipt.png) using **+ → Scan receipt → Open Camera**, selected the recognized **TOTAL USD 11.87** and tapped **Use amount**. He explicitly confirmed that **11.87** filled the expense amount. This is user-confirmed live hardware evidence; the automation separately verifies draft-only handoff and the real Vision fixture. Photos are transient and are not saved with expenses.

## Visual coverage

- Medium iPhone 18 Pro / iOS 27.0 simulator: nine 1206 × 2622 store captures; gallery passed and all images independently audited.
- Large iPhone 17 Pro Max / iOS 26.5 simulator: nine 1320 × 2868 captures; gallery passed and changed Activity/editor audited.
- iPad Pro 13-inch (M5) / iPadOS 27.0 simulator: nine actual portrait iPhone compatibility-window captures; workflow and visual audit passed. This is not native iPad, landscape or arbitrary-window coverage.
- [Twelve month captures](months): `/private/tmp/expense-seasonal-all-months-fixed.xcresult` passed with exact month-title assertions. January crown appears only in January; each month’s scene matches its label. The walkthrough caught and verified the fix for automatic List-row month-button dispatch.
- Complete art sources, prompts and per-agent inspection notes live in `design/header/months/` under the repository root.

Source of neutral store captures predates only the final month-button action-style fix; their artwork, scanner entry point, layouts and content match the final candidate. The twelve-month regression and final physical candidate verify the final navigation behavior.

## Reviewer recording

[Final video](../video/Expense-Tracker-App-Review-1.0.0-1-iPhone.mp4). Raw recordings, including incidental phone home transitions, remain private under ignored `build/releases/1.0.0/raw-device-recordings/`. Only the inspected trimmed clip is included in the release package. The reviewer clip covers the main ledger flow and navigation; it does not claim to show live camera recognition or all bill/budget paths.

## Privacy and dependency checks

Public privacy/support GitHub pages returned HTTP 200 without authentication on December 12, 2026; served raw text matched the final camera-aware policy/support sources.

`PrivacyInfo.xcprivacy`, `PrivacyPolicy.md`, `Support.md`, `Acknowledgments.md` and all twelve compiled monthly assets were verified in the archive. App Store distribution export and strict signature verification passed; upload processing remains separate.

CalendarKit is pinned at `7b3b160cbcf6d06e449d9b10bdcde50d6e17da9e`, with no resolved transitive package dependencies. DateToolsSwift is not embedded. Sources scan found no required-reason UserDefaults/CFPreferences, file timestamp, disk-space or system-uptime calls. CalendarKit’s MIT notice is bundled. The app’s local preferences declare UserDefaults reason CA92.1.

## Limits and resolved diagnostics

Earlier raw automation used the combined switch label’s center and failed to invoke its track; targeted track taps verified the real permission flow. Earlier row assertions ran before scrolling lazy ledger content; visible-row checks now pass. XCTest teardown blocks restore Calendar export even after an assertion failure.

VoiceOver was explicitly disabled and confirmed off at Stefan’s request. A prior speech automation attempt could not obtain speech. That check is opt-in and was not rerun; complete VoiceOver coverage is not claimed. Other gaps: full iPad landscape/resizing coverage. Preexisting cosmetic count-label singularization is noted in the release guide.
