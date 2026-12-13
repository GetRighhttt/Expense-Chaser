# Expense Chaser 1.0.0 release guide

**Last recorded December 12, 2026: ready to submit, final Submit for Review not pressed.** See the [submission check](submission-check.md). This guide records that preparation session; live App Store Connect status has not been rechecked.

## Archived candidate

- Public name: **Expense Chaser**. Subtitle: **Everyday spending, simplified**.
- Version **1.0.0 (2)**, source **cff979703bd6d4941594cc1dccd0ee66d5526c91**. Rename source `b65d944`; build 2 adds the approved penny/train app icon and build number.
- Bundle ID `com.stefanbayne.expensetracker`, team `5P5T7XT5P2`; existing storage identifiers preserved.
- iPhone-only, portrait, iOS 18+, USD. Xcode 27.2 / iOS 27.2 SDK.
- Archive: `build/releases/1.0.0/ExpenseChaser-1.0.0-2.xcarchive`.
- Local Apple Distribution IPA: `build/releases/1.0.0/chaser-build2-distribution/ExpenseTracker.ipa`. Strict signature verification passed.
- [Artifact identities](archive.json). Prior build 1 metadata is retained in archive-build1.json.

Current source includes the later five-second scan deadline and focused scan, ledger-loading and insights cleanup (`e79abbf`). Those changes passed 55 core tests and a generic iOS Debug build. They are not included in the build 2 archive, screenshots or reviewer recording below. A release containing them needs a new archive and release verification.

## Last recorded App Store Connect state

[Expense Chaser version draft](https://appstoreconnect.apple.com/apps/6846503178/distribution/ios/version/inflight), app ID **6846503178**.

- Approved name and subtitle saved. Finance primary category, Productivity secondary, content-rights answer saved after Stefan’s confirmation. Age rating 4+.
- Description, promotional text, keywords, support URL, copyright, version and reviewer contact saved. Sign-in required off.
- Seven store screenshots uploaded. [Media notes](screenshots/README.md).
- Privacy published as Data Not Collected, with the privacy policy URL populated.
- Free launch. Stefan changed availability to **all 175 countries/regions**. Mac and Vision Pro opt-ins were turned off for this iPhone release. Regional security/AIGC entries showed Active at the last read.
- Build 2 processed, replaced build 1, and remained selected after Save and reload.
- Reviewer notes and the private build 2 walkthrough attachment were saved and verified after reload.
- The product page header was saved and checked in the iPhone preview.
- Automatic release after approval selected. Add for Review validation succeeded; Draft Submission showed Item Ready to Submit for 1.0.0 (2). Final Submit for Review was not pressed.

## Before submission

Review the [dated submission check](submission-check.md) against the live draft before continuing. Confirm which source should ship: the recorded build 2 archive or a new build containing the scan deadline. A new build needs fresh archive identity, upload selection and release verification. Stefan requested a final review before Submit for Review.

## Verification

51 core tests / 9 suites passed after rename. Two physical renamed Release checks passed (expense save/relaunch and scanner review); final build 2 archived-candidate main-flow recording passed. Device: physical iPhone 17 Pro / iOS 27.3 RC (24C65). The ledger contains clearly labeled review samples. Complete VoiceOver coverage is not claimed and VoiceOver remains off at Stefan’s request.

The prior candidate’s 12 monthly scenes, scanner OCR/live camera, Calendar permission/export and iPad compatibility evidence remains in [QA](qa/README.md). Build 2 changes only branding and the icon. See [video notes](video/README.md), [listing](listing.md), [promo kit](promo.md), [privacy](../../privacy-policy.md) and [support](../../support.md).

## Implementation review

The app keeps its existing MVVM/data/domain layout. Review `ReceiptScanViewModel` for permission/request/cancellation state, `VisionReceiptReader` for local OCR, `ReceiptAmountRules` for conservative USD candidates and `ExpenseEditorView` for draft-only handoff. Expense storage/schema is unchanged. `ExpenseHeaderScene` maps the selected month to presentation assets. Month-arrow buttons now use explicit plain styling so SwiftUI does not dispatch both actions as one List-row action.

Known coverage limits: iPad landscape/resizing and a full VoiceOver audit remain outside this verification. One preexisting cosmetic count label reads “1 entries”; it does not affect calculations or navigation.

## Apple references

[Privacy details](https://developer.apple.com/app-store/app-privacy-details/) · [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) · [Current SDK requirements](https://developer.apple.com/support/upcoming-requirements/)
