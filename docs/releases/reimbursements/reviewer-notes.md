# App Review notes — 1.0.0 (3)

Expense Chaser tracks reimbursements and money owed to the user. It stores USD claims and manually entered repayments on-device. No account, bank connection or payment processing is required.

1. Complete the introduction and open **Outstanding**. Tap **Add a claim** on an empty ledger or **+** when claims already exist.
2. Enter Conference travel, Acme Studio and 240 USD, then tap **Save**.
3. Open Conference travel. Enter 90 under **Record money received** and tap **Record repayment**. **Remaining** shows $150.00.
4. Return to **Outstanding** or open **People** to see the remaining balance. Open the claim again and record 150 USD. The claim clears from **Outstanding** and remains visible in **History**.

Outstanding claims stay visible across months. **Share summary** opens the system share sheet so users can choose where to send the summary.

Receipt scanning recognizes suggested amounts on-device. Users review the suggestion and explicitly save the claim. Scanning photos are discarded. Users may separately attach a receipt photo or image/PDF file smaller than 15 MB, stored in protected app-local storage, with preview and system sharing. Deleting a claim removes its attachment. Manual entry works without camera permission.

Optional local follow-up notifications require permission and a future follow-up date on an unpaid claim. Up to the nearest 60 upcoming reminders are scheduled. Full repayment and deletion cancel pending reminders; reminders never contact payers.

Open Spending tools on the Outstanding tab for purchases, budgets, bills, calendar, insights and places. Merchant maps require internet. Optional Apple Calendar export is for expenses and does not schedule claim reminders.

## Testing

We tested each feature as it was completed and repeated the core workflows during release preparation. All 70 automated tests passed, including coverage for claim persistence, partial repayments, receipt attachment handling, and reminder scheduling. We repeated the reimbursement workflow on a physical iPhone, checked portrait and landscape on a 13-inch iPad Pro simulator, and exercised claim entry and partial repayment on an Apple silicon Mac running the iPad app.

The attached walkthrough was recorded on a physical iPhone 17 Pro running iOS 27.3 with version 1.0.0 build 3. It shows launch, a $240 sample claim, a $90 partial repayment, and the final payment in History.

Support: stefanbusiness95@gmail.com
