# Expense Tracker 1.0.0 release guide

Release evidence is complete and public policy/support text is verified. App Store Connect upload, processing, listing saves and submission have not started. Keep the Chrome workflow separate from the verified evidence below.

## Candidate

| Item | Verified value |
| --- | --- |
| Version / local build | **1.0.0 (1)**; confirm build availability when creating/selecting the App Store record |
| Bundle / team | `com.stefanbayne.expensetracker` / `5P5T7XT5P2` |
| Source | `c0872e92bc1440784a2bb69e767bcc9d06826adc` on `master` |
| Toolchain | Xcode 27.2, iOS 27.2 SDK, iOS 18 minimum |
| Target | iPhone-only; portrait. iPad compatibility-window QA is separate from native iPad support |
| Archive | `build/releases/1.0.0/ExpenseTracker-1.0.0-1.xcarchive` |
| Distribution IPA | `build/releases/1.0.0/distribution/ExpenseTracker.ipa` |
| Signing | Development-signed archive and Apple Distribution IPA; export and strict signature verification passed |
| App Store Connect | Earlier read-only app-list check found no Expense Tracker record. No app record, build upload or submission was created by this release workflow |

[Artifact identities and SHA-256 hashes](archive.json). Archives, logs and raw device recordings are preserved in the ignored local `build/releases/1.0.0/` directory. The final reviewer clip and nonpersonal screenshots are committed with the release documents.

## Evidence

| Check | Result |
| --- | --- |
| Core tests | **51 tests / 9 suites passed**, including persistence, dates, recurrence, budgets, scanner permission/cancellation state, candidate selection and real Vision OCR |
| Final physical Release QA | **3 tests passed, 0 failures, 0 skips**: new expense/save/relaunch, live Calendar denial/grant/export/persistence/restored off, and scanner manual review into an unsaved draft |
| Live camera capture | Stefan confirmed that photographing the supplied sample recognized **TOTAL USD 11.87** and **Use amount** filled **11.87** |
| Monthly scenes | All 12 distinct assets packaged; selected-month UI walkthrough and independent visual audit passed, including January’s crown and December snow |
| Store media | Refreshed medium 1206 × 2622 and large 1320 × 2868 iPhone sets, nine each; no alpha; independent visual audits passed |
| iPad compatibility | Refreshed nine-screen workflow and visual audit passed on iPad Pro 13-inch (M5) simulator / iPadOS 27.0, portrait compatibility window |
| Policies / notices | Privacy, support and CalendarKit MIT acknowledgment bundled offline; public sources linked below |
| Formatting | Final Swift-format and whitespace checks passed |
| VoiceOver | Confirmed **off** at Stefan’s request. Automatic speech QA is opt-in; complete VoiceOver coverage is not claimed |

Physical device: **iPhone 17 Pro, iOS 27.3 RC (24C65)**. Normal ledger was inspected empty before release testing. Subsequent normal-app records are clearly labeled review samples. QA added 1¢ Calendar probe copies; these independent calendar copies are not removed by deleting their ledger entries.

[Detailed QA record](qa/README.md) · [Media provenance](screenshots/README.md) · [Monthly app captures](qa/months) · [Twelve artwork variants and prompts](../../../design/header/months/README.md)

## Reviewer and listing package

- [Listing copy](listing.md), [promotional kit](promo.md), [reviewer notes](reviewer-notes.md).
- [Physical reviewer video](video/Expense-Tracker-App-Review-1.0.0-1-iPhone.mp4). Final export is portrait, silent and trimmed to remove incidental phone home-screen footage. Opening, save, visible result, relaunch result, navigation and ending were inspected. Video identity and exact edits are recorded in [video notes](video/README.md).
- [Public privacy policy](https://github.com/GetRighhttt/Expense-Tracker-iOS/blob/master/docs/privacy-policy.md) and [support](https://github.com/GetRighhttt/Expense-Tracker-iOS/blob/master/docs/support.md). Support contact: **stefanbusiness95@gmail.com**.
- In-app Settings provides offline Privacy policy, Help, Contact support and Acknowledgments.

The photo scanner is optional and on-device. It suggests USD amounts only, identifies totals versus subtotal/tax/tip/payment/change, requires review and never saves an expense automatically. Captured photos are discarded rather than attached to records. Core expense entry remains available without camera permission or internet; merchant search and map content need internet.

## Chrome / App Store Connect checklist

1. Create or verify the correct app record and bundle ID; confirm the next unused build for version 1.0.0. Inspect existing account agreements, pricing and availability rather than assuming them.
2. Upload and validate the distribution candidate, wait for processing and verify the selected build. Local export does not establish Apple upload acceptance.
3. Save the listing, public support/privacy URLs, screenshot slots, age-rating/content-rights answers and App Privacy response. Proposed App Privacy: Data Not Collected, consistent with on-device processing and Apple’s framework guidance.
4. Save reviewer notes and attach the verified physical video in **App Review Information → Attachment**. Confirm the attachment is saved and the selected build matches the recording.
5. Default release mode is **Automatically release this version** after approval. Verify this setting before any authorized submission.

No Chrome submission steps have been performed by the parent release thread. A separate implementation thread made an earlier read-only app-list check and reported no matching record.

## Implementation review

The app keeps its existing MVVM/data/domain layout. Review `ReceiptScanViewModel` for permission/request/cancellation state, `VisionReceiptReader` for local OCR, `ReceiptAmountRules` for conservative USD candidates and `ExpenseEditorView` for draft-only handoff. Expense storage/schema is unchanged. `ExpenseHeaderScene` maps the selected month to presentation assets. Month-arrow buttons now use explicit plain styling so SwiftUI does not dispatch both actions as one List-row action.

Known coverage limits: iPad landscape/resizing and a full VoiceOver audit remain outside this verification. One preexisting cosmetic count label reads “1 entries”; it does not affect calculations or navigation.

## Apple references

[Privacy details](https://developer.apple.com/app-store/app-privacy-details/) · [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) · [Current SDK requirements](https://developer.apple.com/support/upcoming-requirements/)
