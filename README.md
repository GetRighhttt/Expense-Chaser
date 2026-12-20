# Expense Chaser

![Expense Chaser artwork with a copper penny, ledger, and wooded landscape](docs/readme-header.jpg)

An iPhone and iPad companion for reimbursements and money people owe you. Track outstanding claims across months, group balances by payer, and record partial repayments until you are paid back.

Version 1.0.0 build 3 is the reimbursement release candidate. See the [release guide](docs/releases/reimbursements/README.md) for build, device, and App Store Connect status.

I first built this idea in [Flutter](https://github.com/GetRighhttt/ExpenseTrackerFlutter). This rebuild uses SwiftUI and a new copper-and-forest design, with native charts, maps, and calendar integration.

## Screenshots

Captured on a physical iPhone 17 Pro with an isolated sample ledger. Tap an image to see the full screen.

| Outstanding | Partial repayment | People |
| :---: | :---: | :---: |
| <a href="docs/releases/reimbursements/screenshots/02-outstanding.png"><img src="docs/releases/reimbursements/screenshots/02-outstanding.png" width="220" alt="Outstanding claim and spending tools"></a> | <a href="docs/releases/reimbursements/screenshots/04-remaining.png"><img src="docs/releases/reimbursements/screenshots/04-remaining.png" width="220" alt="Remaining balance after a partial repayment"></a> | <a href="docs/releases/reimbursements/screenshots/05-people.png"><img src="docs/releases/reimbursements/screenshots/05-people.png" width="220" alt="Outstanding balances grouped by payer"></a> |

[Watch the reimbursement walkthrough](docs/releases/reimbursements/video/Expense-Chaser-Ledger-iPhone.mp4).

### Spending tools

These screenshots show the original spending ledger.

| Activity | Calendar | Insights |
| :---: | :---: | :---: |
| <a href="docs/screenshots/ios-activity.png"><img src="docs/screenshots/ios-activity.png" width="220" alt="Monthly spending, budget progress and recent expenses"></a> | <a href="docs/screenshots/ios-calendar.png"><img src="docs/screenshots/ios-calendar.png" width="220" alt="Spending days and upcoming bill markers in the monthly calendar"></a> | <a href="docs/screenshots/ios-insights.png"><img src="docs/screenshots/ios-insights.png" width="220" alt="Daily spending chart and comparison with the previous month"></a> |

| Budgets | Recurring bills | Places |
| :---: | :---: | :---: |
| <a href="docs/screenshots/ios-budgets.png"><img src="docs/screenshots/ios-budgets.png" width="220" alt="Overall and category budget progress with remaining and over-budget amounts"></a> | <a href="docs/screenshots/ios-bills.png"><img src="docs/screenshots/ios-bills.png" width="220" alt="Upcoming recurring bills with payment actions"></a> | <a href="docs/screenshots/ios-places.png"><img src="docs/screenshots/ios-places.png" width="220" alt="Merchant map with grouped purchase amounts"></a> |

| Add an expense | Settings | Introduction |
| :---: | :---: | :---: |
| <a href="docs/screenshots/ios-add-expense.png"><img src="docs/screenshots/ios-add-expense.png" width="220" alt="Amount-first expense form with category, date and optional place"></a> | <a href="docs/screenshots/ios-settings.png"><img src="docs/screenshots/ios-settings.png" width="220" alt="Transaction sound and optional Apple Calendar settings"></a> | <a href="docs/screenshots/ios-introduction.png"><img src="docs/screenshots/ios-introduction.png" width="220" alt="First-run introduction with penny and ledger artwork"></a> |

## Features

- Track claims by payer, description, amount owed and purchase date, with optional expected/requested dates and notes.
- Keep outstanding balances across months; group them by payer and review repayment history.
- Record partial or full repayments and correct repayment entries.
- Convert an existing purchase into a claim without treating all old purchases as money owed.
- Scan receipt amounts on-device and review before saving. Scanning photos are transient.
- Separately attach a receipt photo or image/PDF file smaller than 15 MB; preview and share the saved attachment.
- Opt into local follow-up notifications for unpaid claims. Notifications remind you without contacting payers.
- Share a claim summary through the system share sheet.
- Open Purchases, Budgets, Bills, Calendar, Insights and Places directly from Spending tools on the Outstanding tab. The same tools remain available in Settings.

The ledger and attachments are stored on-device. Amounts use USD. Repayments are entered manually; the app does not connect to banks or transfer money. New reimbursement workflow verification is tracked in the release-preparation guide.

## Architecture and technology

SwiftUI views render Observation-backed ViewModels. Domain code owns money, budgets, and recurrence rules. Data code owns storage, on-device text recognition, and calendar access. Views own navigation, focus, map cameras, and animation.

| Area | Implementation |
| --- | --- |
| UI and state | SwiftUI, Observation, MVVM |
| Storage | Core Data / SQLite, integer cents, civil dates |
| Native tools | Swift Charts, MapKit, CalendarKit, EventKit |
| Feedback | SwiftUI motion, AVFoundation audio, UIKit haptics |
| Tests | Swift Testing and XCTest UI tests |

## Run locally

Use macOS and Xcode 27.2. The app targets iOS 18 and later.

```sh
git clone https://github.com/GetRighhttt/Expense-Tracker-iOS.git
cd Expense-Tracker-iOS
open ExpenseTracker.xcodeproj
```

Select the `ExpenseTracker` scheme, choose your development team, and run on an iPhone. No API keys are required.

## Verification and engineering notes

```sh
swift test
```

The core suite has 70 passing tests covering reimbursements, receipt attachments, reminders, existing ledger persistence, and receipt scanning. Physical-iPhone checks cover expense persistence, bill payments, category budgets, insight drill-downs, maps, and larger text. See the [engineering notes](docs/ENGINEERING.md) for build commands, calendar behavior, and remaining checks. Earlier dark-mode captures are in [media](media).

Questions and feedback: stefanbusiness95@gmail.com

## Release preparation

See the [build 3 release guide](docs/releases/reimbursements/README.md) for the current candidate and [build 2 release evidence](docs/releases/1.0.0/README.md) for the original spending-ledger draft.

## Device compatibility

The app targets iPhone and iPad. The reimbursement workflow was tested on an iPad simulator and on an Apple silicon Mac running the iPad app. Mac App Store availability is pending.
