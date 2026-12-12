# Expense Tracker

A SwiftUI expense ledger for iPhone, with copper pennies, forest green accents, a spending calendar, merchant maps and interactive charts.

Open [ExpenseTracker.xcodeproj](ExpenseTracker.xcodeproj) and select the **ExpenseTracker** scheme. The app targets iOS 18 or later; the first build uses Xcode 27.2 and the workspace’s configured development team. The bundle identifier is `com.stefanbayne.expensetracker`.

## Working in the current build

- Native branded launch screen, a skippable three-page introduction and Settings replay.
- On-device expenses: add, edit, month/category filters, title/place search, delete and undo.
- Monthly overall and optional category budgets with remaining/over-budget status, contributing-purchase drill-down, blank-to-remove limits, and copy-last-month support.
- A SwiftUI month calendar and a CalendarKit all-day agenda. Date-only expenses do not acquire invented purchase times. Filled dots mark actual spending and rings mark the next due occurrence of an active bill.
- Swift Charts daily spending, touch selection, editable day/category transaction drill-down, a text alternative for daily amounts, and previous-month comparison with explicit date ranges. Current months compare equal elapsed days capped to the shorter month; historical months compare full months.
- Weekly/monthly/yearly recurring bills, actual payment amount/date confirmation, skip, pause/resume and recent occurrence history. Plans never count as spending; confirming payment atomically creates one expense and advances one occurrence. A Paid stamp and ca-ching confirm success. Deleting a paid expense does not reopen its settled occurrence.
- Optional merchant search through MapKit, grouped purchase pins, place details and a list alternative. No device location permission is needed.
- Currency Converter’s counter-rotating loading motion adapted to pennies with “Cashing…”. Genuine loading only; no forced splash delay.
- A brief penny burst, success haptic and original ca-ching audio after a new expense is durably saved. Sound can be turned off and respects silent mode. Edits receive quieter feedback.
- Optional Apple Calendar export in Settings, **off by default**. Enabling requests write-only EventKit access. Each new expense is copied as an all-day event to the default calendar; the app does not read existing events. This is a one-way copy: editing/deleting an expense does not change its Calendar copy, and turning the setting off stops future copies. Permission denial or export failure never discards a locally saved expense.

Real installations start empty. Illustration amounts belong only to onboarding artwork; device UI checks use an isolated ledger and preference suite.

## Code organization

The project follows the workspace’s MVVM conventions with Observation. `LedgerViewModel` owns expense actions and persistence lifecycles. `CalendarSettingsViewModel` owns the opt-in, permission request and export coordination. `BillsViewModel`, `BudgetEditorViewModel` and `InsightsViewModel` own their feature presentation and actions while sharing durable ledger operations. SwiftUI views own navigation, focus, camera and animation state.

- `Domain`: expenses, exact monetary validation, calendar/export contracts and spending calculations.
- `Data`: atomic JSON storage, versioned records/civil dates and the write-only EventKit adapter.
- `Presentation`: feature screens, display formatting, search lifecycle and shared visual components.
- `App`: dependency composition, launch flow, tabs and settings presentation.

Expenses store amounts in integer cents and civil Gregorian dates, so traveling does not shift a purchase into the previous day. The first build records USD only. Storage failures leave the previous file intact, and an unreadable file is not replaced with an empty ledger. Version 2 storage reads the original ledger format and preserves existing records. Save snapshots capture their time zone; live time-zone notifications rebase date-only screen/domain values. Non-Gregorian budget keys include their calendar period identity.

Motion follows `ui-animation-extensions` from the host skill catalog, with the implementation in `Animation+PennyMotion.swift`. Map composition follows the host `mobile-map-design` skill. Swift code was formatted with the project’s `.swift-format` configuration and reviewed using `swift-code-cleanup`.

## Build and checks

```sh
xcodebuild -project ExpenseTracker.xcodeproj -scheme ExpenseTracker \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates build
swift test
```

The lightweight Swift package compiles the same domain, storage and ViewModel files used by the app. It verifies exact/locale-aware amounts, month boundaries, persistence, edit/undo identity, failed writes and Calendar opt-in/export behavior using a test writer. It does not access real calendars.

The Xcode scheme includes iPhone UI checks for onboarding, save/edit/relaunch, calendar/agenda/insights navigation, the default Calendar setting, live merchant search/map/list, and the accessibility-size date picker. Debug-only `--ui-testing` uses a separate ledger; `--reset-ui-testing` clears only that test ledger and its preferences. Neither option exists in Release builds.

Full-device screenshots from verification are stored in `media`. App icon artwork and generation notes are in `design`.

## Verification — December 12, 2026

- Signed iOS build installed and launched on the connected physical iPhone 17 Pro.
- Eight core tests passed, including Calendar opt-in, denied access and failed export using a test writer.
- Three physical-device UI workflows passed across targeted runs: the introduction/save/edit/relaunch/navigation flow, live merchant search and map/list, and accessibility-size calendar selection.
- Full-screen captures were reviewed; the floating add action, dark-mode accent contrast, large-text headers and single-location map framing were adjusted from those captures.
- Swift formatting lint and property-list/project validation passed.
- Live EventKit permission granting/event creation, full VoiceOver navigation, and comprehensive light-mode verification remain untested. Calendar tests do not create real events.

## Next feature increment

Three feature agents implemented recurring bills, category budgets and interactive insights; the shared storage/actions and calendar integration were reviewed together. The combined core suite now has 32 passing tests, including first-version migration, duplicate/stale payment rejection, failed-payment atomicity, non-Gregorian month keys and captured time zones. The physical-device feature check passed using an isolated ledger and covers creating/paying a bill, setting an overall/category budget, observing an exact excess, opening an insight category’s transactions and relaunch persistence.

The storage boundary changed to a versioned snapshot containing expenses, monthly/category limits, bill schedules and settlements. Review `Data/ExpenseStore.swift` and `Presentation/Activity/LedgerViewModel.swift` for that coordination. The feature views do not perform storage writes directly.

## Remaining roadmap

Calendar heat intensity, recurring-bill editing/ending and reminders, CSV export and custom currency selection remain planned. Accessibility support is implemented through semantic text, Dynamic Type and Reduce Motion; a full VoiceOver and real Calendar export pass remains part of continuing device review. The Currency source reference was found at `StudioProjects/CurrencyConverter/kmp/iosApp/CurrencyConverter/Animation+AppMotion.swift` on this Mac.

## References and assets

- Original behavior: [ExpenseTrackerFlutter](https://github.com/GetRighhttt/ExpenseTrackerFlutter).
- [CalendarKit](https://github.com/richardtop/CalendarKit) is integrated through a narrow SwiftUI adapter and pinned in `Package.resolved` (MIT license).
- [MapKit for SwiftUI](https://developer.apple.com/documentation/mapkit/mapkit-for-swiftui), [Swift Charts](https://developer.apple.com/documentation/charts) and [EventKit access guidance](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui).
- Design research included the public [Appetite UI finance overview](https://www.appetiteui.com/docs/screens-finance). The Figma Community listing was inaccessible; no Figma artwork was copied. The app’s penny illustrations and layout are original.
- App icon generated with the built-in image tool; prompt and original output are preserved in `design/app-icon.md`. Ca-ching audio is an original synthesized two-strike chime, not sampled from another app.
- Public support contact: stefanbusiness95@gmail.com.
