# Version 1.0.0 store media

`iphone-large/` contains nine actual full-screen captures at 1320 × 2868, from an iPhone 17 Pro Max simulator. The successful `testReadmeGallery` run uses an isolated illustrative ledger, Debug configuration at release-source commit `9a7264d`, with the same final UI and assets as the 1.0.0 archive. No screenshot resizing or fabricated interface content was used. Simulator media is separate from the required physical Release reviewer video.

Result bundle: `/private/tmp/expense-release-large-gallery-arm64.xcresult`. Initial build attempted x86_64 and failed to resolve CalendarKit; native arm64 retry passed.

The nine images cover Activity, Calendar, Bills, Insights, Budgets, Places, Add expense, Settings and Introduction. Visual inspection passed for all nine. Suggested listing order: Activity, Add expense, Calendar, Budgets, Insights, Places, Bills. Keep Settings/Introduction as QA. The current Apple specification requires the medium Dynamic Island slot; capture that final layout as well. Existing physical-device screenshots under `docs/screenshots` predate the header and should not replace this release set.

`iphone-medium/` contains the matching nine 1206 × 2622 captures from an iPhone 18 Pro simulator on iOS 27.0. Its gallery workflow passed. Both sets have no alpha channel and fit Apple's documented display slots. Capture result: `/private/tmp/expense-release-medium-gallery.xcresult`. The medium slot is the required set under the currently published screenshot specification; the large set adds coverage.

Final independent audit passed all nine medium-display images and all nine iPad compatibility captures. Medium and large store sets are ready for upload once the physical-device evidence gate is complete.
