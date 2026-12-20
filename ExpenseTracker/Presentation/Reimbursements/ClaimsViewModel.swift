//
//  ClaimsViewModel.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation

/// Maps saved claims into the cross-month follow-up lists shown by the reimbursement screens.
struct ClaimsViewModel {
    enum Mode { case outstanding, people, history }

    let claims: [ReimbursementClaim]
    let today: Date
    var outstandingCents: Int { claims.reduce(0) { $0 + $1.remainingCents } }

    /// Summarizes the entire ledger, giving late repayments priority over new requests.
    func ledgerMessage(money: (Int) -> String, compact: Bool = false) -> String {
        guard !claims.isEmpty else {
            return compact ? "Who owes you?" : "Covered lunch or a work trip? Add who owes you and how much."
        }

        let open = claims.filter { !$0.isPaid }
        guard !open.isEmpty else {
            return compact ? "All caught up." : "You’re all caught up. Your repayments are in History."
        }

        let overdue = open.filter { ($0.dueDate ?? .distantFuture) < today }
        if !overdue.isEmpty {
            let amount = money(overdue.reduce(0) { $0 + $1.remainingCents })
            return compact
                ? "\(amount) overdue" : "You have \(amount) overdue. It’s a good time to follow up."
        }

        if compact {
            return open.count == 1 ? "1 open claim" : "\(open.count) open claims"
        }
        if let claim = open.first, open.count == 1, claim.payer.count <= 30 {
            return message(for: claim, money: money)
        }

        let ready = open.filter { $0.requestedDate == nil && $0.repaidCents == 0 }.count
        if ready == 1 { return "You have one claim ready to send." }
        if ready > 1 { return "You have \(ready) claims ready to send." }

        return open.count == 1
            ? "You’re waiting for one repayment."
            : "You’re waiting for repayments on \(open.count) claims."
    }

    private func message(for claim: ReimbursementClaim, money: (Int) -> String) -> String {
        if claim.repaidCents > 0 {
            return "You’ve received \(money(claim.repaidCents)) from \(claim.payer) so far."
        }
        if claim.requestedDate == nil {
            return "You’re ready to ask \(claim.payer) to pay you back."
        }
        return "You’re waiting for a payment from \(claim.payer)."
    }

    func visible(mode: Mode, query: String) -> [ReimbursementClaim] {
        claims.filter {
            let belongsInList = mode == .history ? !$0.repayments.isEmpty : !$0.isPaid
            guard belongsInList else { return false }

            return query.isEmpty
                || $0.title.localizedCaseInsensitiveContains(query)
                || $0.payer.localizedCaseInsensitiveContains(query)
        }.sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    func status(_ claim: ReimbursementClaim) -> String {
        if claim.isPaid { return "Paid back" }
        if claim.repaidCents > 0 { return "Partially repaid" }
        return claim.requestedDate == nil ? "Ready to request" : "Requested"
    }
}
