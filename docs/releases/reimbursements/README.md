# Expense Chaser 1.0.0 (3)

The release candidate is the universal iPhone and iPad app, bundle ID `com.stefanbayne.expensetracker`. It targets iOS and iPadOS 18 or later. Apple silicon Macs use the iPad app. Xcode 27.2 and the iOS 27.2 SDK built the signed Release archive from commit `faefe37` on `release/expense-chaser-reimbursements`.

## Verification

- All 70 package tests passed, including reimbursement persistence, payments, receipt attachments and follow-ups. The archive reports Swift concurrency warnings in CoreDataLedger and an unused app icon asset.
- On an iPhone 17 Pro running iOS 27.3, Debug UI tests passed for all six Spending tools, purchase conversion that preserved the original $80 purchase, and a $120 claim with a $45 repayment retained after relaunch. Recording the remaining $75 cleared the claim from Outstanding. The earlier large-text check also passed.
- On the 13-inch iPad Pro (M5) simulator running iPadOS 27.0, the Debug workflow passed in portrait and landscape. It covered claim entry, partial repayment, file picker cancellation and relaunch. The [portrait](qa/ipad-outstanding-portrait.png) and [rotation](qa/ipad-outstanding-landscape.png) captures show the tested windowed layouts.
- On Apple silicon running macOS 27.2.1, mouse and keyboard were used to create a $240 sample claim, cancel the native file picker, record $90 and confirm $150 remaining. The revised dashboard was inspected in a wider Mac window with all six spending tools visible.

## Screenshots and review evidence

- The draft's medium iPhone gallery now starts with [Outstanding](screenshots/iphone-store/02-outstanding.png), [partial repayment](screenshots/iphone-store/03-partial-payment.png) and [History](screenshots/iphone-store/07-history.png), followed by seven existing spending-tool screenshots. The [eight clean iPhone captures](screenshots/iphone-store/) came from a passing sample walkthrough on an iPhone 18 Pro simulator with iOS 27.0. Each is a 1206 × 2622 RGB PNG. The earlier physical iPhone screenshots are in the parent directory.
- The [55-second iPhone walkthrough](video/Expense-Chaser-Ledger-iPhone.mp4) is a silent 884 × 1920 video of the Debug sample ledger on the physical iPhone 17 Pro. It shows a $240 claim, $90 received, the $150 remaining balance, People, settlement and History. It starts after launch. The UI test logged a transient invalid frame warning after saving. The reviewed captures show the complete header.
- The [three 13-inch iPad store screenshots](screenshots/ipad-13-inch/) show Outstanding, partial repayment and the remaining balance. They use the simulator's full display at 2064 × 2752 or 2752 × 2064. App Store Connect retained all three after reloading the draft. The ten iPhone screenshots and their order were also verified after reload.
- [App Review walkthrough](video/Expense-Chaser-App-Review-1.0.0-3-iPhone.mp4) shows the signed build 3 archive running on a physical iPhone 17 Pro with iOS 27.3. The 59-second silent MP4 shows launch, claim creation, a $90 partial repayment on $240, the $150 balance, and the paid History entry. The UI test passed and removed the sample claim afterward.

## App Store Connect

- The [existing record](https://appstoreconnect.apple.com/apps/6846503178/distribution/ios/version/inflight) is editable again. Version 1.0.0 (3) was submitted to App Review on December 19, 2026 at 10:02 p.m. Central time and shows **Waiting for Review**. The reimbursement subtitle, description, promotional text and keywords are saved. Automatic release after approval is selected.
- App Store Connect reports that build 3 has no App Clip. An App Clip would require a new build that bundles it.
- Apple silicon Mac availability is enabled in Pricing and Availability. Pricing and Availability shows 175 storefronts as Available for the eventual release. Vision Pro availability is off.
- Build 3 uploaded, processed and was saved to the 1.0.0 version draft. TestFlight lists it as Ready to Submit. The [App Review submission](https://appstoreconnect.apple.com/apps/6846503178/distribution/reviewsubmissions/details/de1eb3d2-72ae-47ae-9c51-d251888090ec) contains the build 3 walkthrough and [reviewer notes](reviewer-notes.md). The replacement video finished processing and was verified after reloading the draft.
- The on-device receipt import and sharing, notification delivery and permission recovery, and build 2 upgrade checks were left unverified when device QA was stopped. App Privacy displays Data Not Collected. The updated [support](https://github.com/GetRighhttt/Expense-Chaser/blob/master/docs/support.md) and [privacy policy](https://github.com/GetRighhttt/Expense-Chaser/blob/master/docs/privacy-policy.md) are public on GitHub master at commit `e7aef8d`. Both existing App Store Connect links were verified without sign-in and resolve to those pages through GitHub's repository rename redirect.

[Apple SDK requirements](https://developer.apple.com/support/upcoming-requirements/) · [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
