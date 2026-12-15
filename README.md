# Expense Chaser

![Expense Chaser artwork with a copper penny, ledger, and wooded landscape](docs/readme-header.jpg)

A lightweight iPhone expense tracker for everyday spending. Log purchases, see your monthly total, and add budgets or recurring bill tracking when you need them.

I first built this idea in [Flutter](https://github.com/GetRighhttt/ExpenseTrackerFlutter). This rebuild uses SwiftUI and a new copper-and-forest design, with native charts, maps, and calendar integration.

## Screenshots

Captured on a physical iPhone 17 Pro with an isolated demo ledger. Tap an image to see the full screen.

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

- Optionally scan a receipt or price tag on-device, review the suggested USD amount, and fill the expense form. Scans stop waiting after five seconds and let you retry or enter the amount manually. Photos are transient; saving remains explicit.
- Record and edit expenses, search purchases, filter by month or category, and undo a deletion.
- Set monthly and category budgets, copy last month's limits, and inspect contributing purchases.
- Plan weekly, monthly, and yearly bills. Confirm the actual payment amount and date, skip an occurrence, or pause the schedule.
- Review spending through the calendar, CalendarKit day agenda, interactive charts, and merchant maps.
- Get penny animations, a ca-ching sound, and haptic feedback when an expense saves. Sound is optional.
- Choose whether new expenses become all-day Apple Calendar events. Export is off by default; calendar copies do not change when an expense is edited or deleted.

The ledger is stored on-device. This version records USD and starts with an empty ledger outside the screenshot tests.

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

The core suite has 59 passing tests, including real Vision OCR, receipt amount selection, five-second timeout recovery, cancellation, and late-result handling. Physical-iPhone checks cover expense persistence, bill payments, category budgets, insight drill-downs, maps, and larger text. See the [engineering notes](docs/ENGINEERING.md) for build commands, calendar behavior, and remaining checks. Earlier dark-mode captures are in [media](media).

Questions and feedback: stefanbusiness95@gmail.com

## Release preparation

Version 1.0.0 artifacts, store media, privacy links and outstanding physical-device evidence are tracked in the [release guide](docs/releases/1.0.0/README.md).
