//
//  ReimbursementClaim.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation

/// Money owed by one person or organization. Repayments preserve the history of money received.
struct ReimbursementClaim: Identifiable, Equatable, Codable {
    var id = UUID()
    var title: String
    var payer: String
    var cents: Int
    var date: Date
    var dueDate: Date? = nil
    var requestedDate: Date? = nil
    var notes = ""
    var repayments: [ClaimRepayment] = []
    var expenseID: UUID? = nil
    /// Absolute notification time; unlike purchase dates, this retains its instant across time zones.
    var followUpDate: Date? = nil
    var receiptFilename: String? = nil

    var repaidCents: Int { repayments.reduce(0) { $0 + $1.cents } }
    var remainingCents: Int { cents - repaidCents }
    var isPaid: Bool { remainingCents == 0 }
}

/// An individually identifiable repayment, separate from the original purchase.
struct ClaimRepayment: Identifiable, Equatable, Codable {
    var id = UUID()
    var cents: Int
    var date: Date
}

/// Validates money before storage without overflowing when summing untrusted repayments.
enum ReimbursementRules {
    static func isValid(_ claim: ReimbursementClaim) -> Bool {
        guard
            !claim.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !claim.payer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            claim.cents > 0,
            claim.cents <= ExpenseRules.maximumCents,
            claim.date.timeIntervalSinceReferenceDate.isFinite,
            claim.followUpDate?.timeIntervalSinceReferenceDate.isFinite != false,
            claim.dueDate?.timeIntervalSinceReferenceDate.isFinite != false,
            claim.requestedDate?.timeIntervalSinceReferenceDate.isFinite != false,
            Set(claim.repayments.map(\.id)).count == claim.repayments.count
        else { return false }
        if let filename = claim.receiptFilename {
            let path = filename as NSString
            guard path.lastPathComponent == filename,
                ["jpg", "png", "heic", "pdf"].contains(path.pathExtension.lowercased()),
                UUID(uuidString: path.deletingPathExtension) != nil
            else { return false }
        }
        var remaining = claim.cents
        for payment in claim.repayments {
            guard payment.cents > 0, payment.cents <= remaining,
                payment.date.timeIntervalSinceReferenceDate.isFinite
            else { return false }
            remaining -= payment.cents
        }
        return true
    }
}
