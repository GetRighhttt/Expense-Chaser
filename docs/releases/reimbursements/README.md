# Expense Chaser 1.0.0 (3)

The release candidate is the universal iPhone and iPad app, bundle ID `com.stefanbayne.expensetracker`. It targets iOS and iPadOS 18 or later. Apple silicon Macs use the iPad app. Xcode 27.2 and the iOS 27.2 SDK built the local Release archive.

## Verification

- All 70 package tests passed, including reimbursement persistence, payments, receipt attachments and follow-ups. The archive reports Swift concurrency warnings in CoreDataLedger and an unused app icon asset.
- On an iPhone 17 Pro running iOS 27.3, the previous Debug verification covered the six Spending tools, large text, and a $120 claim with a $45 repayment retained after relaunch. The remaining $75 cleared the claim from Outstanding.
- On the 13-inch iPad Pro (M5) simulator running iPadOS 27.0, the Debug workflow passed in portrait and landscape. It covered claim entry, partial repayment, file picker cancellation and relaunch. The [portrait](qa/ipad-outstanding-portrait.png) and [rotation](qa/ipad-outstanding-landscape.png) captures show the tested windowed layouts.
- On Apple silicon running macOS 27.2.1, mouse and keyboard were used to create a $240 sample claim, cancel the native file picker, record $90 and confirm $150 remaining. The revised dashboard was inspected in a wider Mac window with all six spending tools visible.

## Screenshots and review evidence

- The [eight iPhone screenshots](screenshots/) are 1206 × 2622 RGB PNGs and match the medium Dynamic Island slot. Use Outstanding, remaining balance, People and History to explain the main flow.
- The [55-second iPhone walkthrough](video/Expense-Chaser-Ledger-iPhone.mp4) is a silent 884 × 1920 video of the Debug sample ledger on the physical iPhone 17 Pro. It shows a $240 claim, $90 received, the $150 remaining balance, People, settlement and History. It starts after launch. The UI test logged a transient invalid frame warning after saving. The reviewed captures show the complete header.
- Use a full-screen 13-inch iPad screenshot for the universal listing. The windowed iPad captures above document QA.
- Record the signed candidate from launch through settlement on the physical iPhone. Add that recording and the [reviewer notes](reviewer-notes.md) together to App Review Information.

## App Store Connect

- The [existing record](https://appstoreconnect.apple.com/apps/6846503178/distribution/ios/version/inflight) is editable again. Version 1.0.0 is in Prepare for Submission. The reimbursement subtitle, description, promotional text and keywords are saved. Automatic release after approval is selected.
- Apple silicon Mac availability is enabled in Pricing and Availability. The account shows 175 storefronts as Not Available. Verify the intended storefronts before submission. Vision Pro availability is off.
- Builds 1 and 2 are in TestFlight. The draft has no build selected. Its saved App Review attachment still shows build 2 and the previous spending workflow.
- Before submission, verify the candidate’s receipt import and sharing, follow-up delivery, permission recovery, and upgrade from a build 2 ledger. Confirm the updated public support and privacy pages, App Privacy answers, processed build selection, new screenshots and review attachment.

[Apple SDK requirements](https://developer.apple.com/support/upcoming-requirements/) · [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
