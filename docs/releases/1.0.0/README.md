# Expense Chaser 1.0.0 release guide

**Not submitted. Stop before Submit so Stefan can review.**

## Current candidate

- Public name: **Expense Chaser**. Subtitle: **Everyday spending, simplified**.
- Version **1.0.0 (2)**, source **cff979703bd6d4941594cc1dccd0ee66d5526c91**. Rename source `b65d944`; build 2 adds the approved penny/train app icon and build number.
- Bundle ID `com.stefanbayne.expensetracker`, team `5P5T7XT5P2`; existing storage identifiers preserved.
- iPhone-only, portrait, iOS 18+, USD. Xcode 27.2 / iOS 27.2 SDK.
- Archive: `build/releases/1.0.0/ExpenseChaser-1.0.0-2.xcarchive`.
- Local Apple Distribution IPA: `build/releases/1.0.0/chaser-build2-distribution/ExpenseTracker.ipa`. Strict signature verification passed.
- [Artifact identities](archive.json). Prior build 1 metadata is retained in archive-build1.json.

## App Store Connect state

[Expense Chaser version draft](https://appstoreconnect.apple.com/apps/6846503178/distribution/ios/version/inflight), app ID **6846503178**.

- Approved name and subtitle saved. Finance primary category, Productivity secondary, content-rights answer saved after Stefan’s confirmation. Age rating 4+.
- Description, promotional text, keywords, support URL, copyright, version and reviewer contact saved. Sign-in required off.
- Seven store screenshots uploaded. [Media notes](screenshots/README.md).
- Privacy response prepared and publishing confirmed by Stefan. Final published state should be rechecked with the restored browser connection.
- Free launch. Stefan changed availability to **all 175 countries/regions**. Mac and Vision Pro opt-ins were turned off for this iPhone release. Regional security/AIGC entries showed Active at the last read.
- Build 1 processed and was selected before the icon change. **Build 2 upload succeeded and entered processing; its processing and replacement selection are not yet verified in the browser.**
- Default automatic release after approval was selected. No Add for Review or Submit action performed.

## Remaining before Stefan’s Submit review

Computer-use automation disconnected and remains unavailable despite reconnect/reset attempts. Complete these saved-draft actions when restored:

1. Verify build 2 processed, replace selected build 1 with build 2 and save.
2. Paste [reviewer notes](reviewer-notes.md) and attach [the build 2 physical clip](video/Expense-Chaser-App-Review-1.0.0-2-iPhone.mp4). Save and verify both.
3. Recheck screenshots, privacy label, pricing/availability, regional declarations and automatic-release setting against the saved state.
4. Run Apple’s Add for Review validation, resolve any remaining required fields, and **stop before Submit for Review** for Stefan.

## Verification

51 core tests / 9 suites passed after rename. Two physical renamed Release checks passed (expense save/relaunch and scanner review); final build 2 archived-candidate main-flow recording passed. Device: physical iPhone 17 Pro / iOS 27.3 RC (24C65). The ledger contains clearly labeled review samples. Complete VoiceOver coverage is not claimed and VoiceOver remains off at Stefan’s request.

The prior candidate’s 12 monthly scenes, scanner OCR/live camera, Calendar permission/export and iPad compatibility evidence remains in [QA](qa/README.md). Build 2 changes only branding and the icon. See [video notes](video/README.md), [listing](listing.md), [promo kit](promo.md), [privacy](../../privacy-policy.md) and [support](../../support.md).

## Implementation review

The app keeps its existing MVVM/data/domain layout. Review `ReceiptScanViewModel` for permission/request/cancellation state, `VisionReceiptReader` for local OCR, `ReceiptAmountRules` for conservative USD candidates and `ExpenseEditorView` for draft-only handoff. Expense storage/schema is unchanged. `ExpenseHeaderScene` maps the selected month to presentation assets. Month-arrow buttons now use explicit plain styling so SwiftUI does not dispatch both actions as one List-row action.

Known coverage limits: iPad landscape/resizing and a full VoiceOver audit remain outside this verification. One preexisting cosmetic count label reads “1 entries”; it does not affect calculations or navigation.

## Apple references

[Privacy details](https://developer.apple.com/app-store/app-privacy-details/) · [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) · [Current SDK requirements](https://developer.apple.com/support/upcoming-requirements/)
