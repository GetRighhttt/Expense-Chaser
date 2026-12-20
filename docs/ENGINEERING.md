# Engineering notes

## Project layout

```text
ExpenseTracker/
  App/             Dependency composition, launch flow, tabs and settings
  Domain/          Expenses, money validation, budgets, recurrence and comparisons
  Data/            Core Data records, legacy migration, Vision OCR and Calendar writes
  Presentation/    Feature ViewModels, screens, maps and motion
Tests/             Swift Testing domain, persistence and ViewModel tests
UITests/           Isolated iPhone workflow and screenshot checks
```

`LedgerViewModel` owns durable actions and request lifecycles. Feature ViewModels map the ledger into bill lists, budget forms, and spending insights. SwiftUI views own navigation, focus, camera position, and animation state. Motion definitions live beside the relevant feature or in shared penny-motion code.

## Storage and dates

The ledger uses Core Data backed by SQLite, with separate expense, budget, bill, settlement and metadata entities. Amounts use integer cents and date-only values use civil Gregorian components. Managed objects stay on a private context queue in the data layer; ViewModels receive domain snapshots. Each save commits as one transaction and rolls back on failure.

On first opening, the app imports the existing version 1 or 2 JSON ledger and an initialization marker together. The original JSON remains untouched for recovery. Later openings use SQLite without reimporting old records. An unreadable legacy file prevents initialization rather than replacing user data. The programmatic version 1 model is shared by app and persistence tests. Retain old model versions when introducing future schema migrations.

Users add future expenses explicitly. They appear as planned and enter spending automatically on their local calendar date. Foreground and day-change refreshes update totals without creating another expense. Month arrows link months containing entries, budgets or active bill plans, plus the current month; an empty ledger has no arrows.

Save snapshots capture their time zone. The app rebases date-only values after a device time-zone change. Budget period keys include calendar identity for non-Gregorian calendars. Tests cover these rules, first-version migration, failed writes, and month boundaries.

## Bills and budgets

A bill is a plan until payment is confirmed. The expense, settled occurrence, and next due date are written together. Stale or repeated payment actions cannot create a second expense. Skipping adds history without adding spending. Deleting a payment expense does not reopen its bill.

Monthly bills keep their original day after a shorter month; yearly February 29 schedules use February 28 between leap years. Paused schedules keep their next due date until resumed.

Overall and category limits are independent monthly records. A blank limit removes it. Category amounts are guides within overall spending and never add to actual spending totals. Copying prior limits changes only the selected month.

Current-month comparisons use equal elapsed-day counts, capped to the shorter month. Historical comparisons use both full months. Reports show both date ranges and handle a zero baseline without an infinite percentage.

## Apple Calendar

Export starts off. Enabling it requests write-only EventKit access and adds each new expense as an all-day event in the default calendar. The app does not read existing calendar events. This is a one-way copy: editing or deleting an expense does not update the event. Turning export off stops future copies. Failed export leaves the local expense saved and displays a notice.

Calendar permission and export logic are tested with a test writer. Physical Release QA verified live permission denial/grant, expense export without error, persistence and restoration of Calendar export off. Full VoiceOver coverage is not claimed; the service was explicitly disabled at Stefan’s request.

## Build and verification

The project targets iOS 18 or later and was built with Xcode 27.2. Its checked-in development team can be changed in Signing & Capabilities.

```sh
xcodebuild -project ExpenseTracker.xcodeproj -scheme ExpenseTracker \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates build
swift test
xcrun swift-format lint --recursive --strict ExpenseTracker Tests UITests Package.swift
```

The core suite has 59 tests. Physical iPhone 17 Pro checks cover onboarding, add/edit/relaunch, CalendarKit navigation, live merchant search and maps, category budgets, confirmed recurring payments, insight drill-downs, and accessibility-size calendar selection. The README gallery adds a light-mode device capture pass. These checks do not establish complete VoiceOver or accessibility coverage.

`--ui-testing` uses a separate ledger and preference suite. `--reset-ui-testing` clears only those test records. Both are Debug-only. The `testReadmeGallery` workflow also uses `--readme-gallery` and a demo ledger supplied through its test environment; light appearance applies only to that capture process. Normal installations start empty and follow the device appearance.

## References and assets

- Original project: [ExpenseTrackerFlutter](https://github.com/GetRighhttt/ExpenseTrackerFlutter).
- [CalendarKit](https://github.com/richardtop/CalendarKit) is pinned in `Package.resolved` and used through a SwiftUI adapter.
- The penny loading motion reuses timing from Currency Converter. Ca-ching audio is an original synthesized chime.
- App icon artwork and the generation prompt are in [design](../design/app-icon.md).
- [README screenshots](screenshots) use demo purchases and illustrative merchant locations. Earlier verification captures are in [media](../media).

Remaining work includes calendar spending intensity, bill editing/ending and reminders, CSV export, and currency selection.

## Receipt scanning and seasonal presentation

The scanners launch work through `Task.scoped(to:operation:onSuccess:onFailure:)`. `ViewModelTaskScope` tracks handles, removes completed tasks, and cancels outstanding tasks on explicit cleanup or scope release. Callbacks run on the main actor and capture the ViewModel weakly. Cancellation skips result callbacks. Each operation supplies its own background execution where needed. This provides task ownership similar to Kotlin’s `viewModelScope`; screen dismissal still calls the ViewModel’s explicit cleanup method.

`ReceiptScanViewModel` owns camera authorization, recognition task cancellation, a five-second deadline, stale-result suppression and display-ready USD candidates. The deadline restores retry and manual entry immediately, even if recognition has not returned. Expired results cannot replace manual entry or a newer scan. `VisionReceiptReader` runs each scan in an independent background task, forwards cancellation to Vision, and groups text fragments by physical receipt row; domain `ReceiptAmountRules` prioritizes totals, labels other candidates and rejects known explicit foreign-currency markers. Scan images exist only as transient recognition input. Vision may hold transient image bytes until its synchronous work returns. No photo is stored on the ViewModel or ledger, written to disk by the app, logged or uploaded. Use amount fills only the unsaved editor amount; title/date/category and Save remain explicit. New scanner persistence fields or a Core Data migration were not introduced.

The test package bundles a nonpersonal OCR fixture; real Vision recognizes Total USD 11.87, alongside parser, permission, deadline, cancellation, retry and selection checks. Stefan confirmed the same amount through live camera capture on the physical iPhone. Release evidence is in [the version 1.0.0 guide](releases/1.0.0/README.md).

`ExpenseHeaderScene` maps the selected month’s anchor date to twelve Gregorian seasonal assets in the device time zone. It changes presentation, not ledger period boundaries or calculations. Spending totals precede the compact complete scene. Month controls use explicit plain button styling to avoid SwiftUI List-row action aggregation. All twelve selected-month views were captured and visually reviewed.

## Reimbursement update — pending release verification

Claims and nested repayments use a versioned metadata archive committed in the existing Core Data transaction. This retains the original schema rather than introducing a schema migration; existing purchases, budgets and bill settlements stay intact. Loading must validate archive contents before publishing state. Monetary values remain integer cents, with repayment validation preventing overpayment.

Receipt attachments are separate protected local files. Claim persistence commits before obsolete attachment files are cleaned up, so a failed claim save does not remove the previously committed attachment. Scanner images remain transient unless the user separately adds an attachment. Attachment size is limited to less than 15 MB, with image/PDF preview and system sharing.

Optional local notification reconciliation schedules one future follow-up for each eligible unpaid claim, up to the nearest 60 upcoming dates. Fully repaid or deleted claims lose their pending notifications. Permission denial must leave manual claim tracking usable. Notifications do not contact payers.

Physical workflow, migration/relaunch, attachment cleanup and notification delivery verification remain subject to the release candidate checks recorded by the release owner.

The reimbursement candidate now targets both iPhone and iPad. Apple silicon Mac distribution uses the compatible iPad app, with no dedicated macOS or Intel target. Universal archive, iPad layout and Mac input/picker/permission verification must be recorded against the final build.
