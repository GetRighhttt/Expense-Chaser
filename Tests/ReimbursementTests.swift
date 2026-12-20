//
//  ReimbursementTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/20/26.
//

import Foundation
import Testing

@testable import ExpenseCore

struct ReimbursementTests {
    @Test func ledgerIntroductionFollowsRepaymentProgress() {
        let today = Calendar.current.startOfDay(for: .now)
        var claim = ReimbursementClaim(title: "Lunch", payer: "Alex", cents: 2000, date: today)

        func message(_ claims: [ReimbursementClaim]) -> String {
            ClaimsViewModel(claims: claims, today: today).ledgerMessage { "$\($0 / 100)" }
        }
        #expect(message([]).contains("Covered lunch"))
        #expect(message([claim]).contains("ask Alex"))
        let summary = ClaimsViewModel(claims: [claim], today: today)

        #expect(summary.ledgerMessage(money: String.init, compact: true) == "1 open claim")
        var other = ReimbursementClaim(title: "Taxi", payer: "Sam", cents: 3000, date: today)

        #expect(message([claim, other]).contains("2 claims"))
        claim.requestedDate = today
        #expect(message([claim]).contains("waiting for a payment from Alex"))
        claim.repayments = [ClaimRepayment(cents: 500, date: today)]
        claim.dueDate = today
        #expect(message([claim]).contains("$5 from Alex"))
        claim.dueDate = .distantPast
        #expect(message([claim, other]).contains("$15 overdue"))
        other.dueDate = .distantPast
        #expect(message([claim, other]).contains("$45 overdue"))
        claim.repayments.append(ClaimRepayment(cents: 1500, date: today))

        #expect(message([claim]).contains("all caught up"))
    }

    @Test func partialPaymentsAndOverpayments() {
        var claim = ReimbursementClaim(title: "Travel", payer: "Acme", cents: 20000, date: .now)
        claim.repayments = [ClaimRepayment(cents: 7500, date: .now)]
        #expect(ReimbursementRules.isValid(claim))
        #expect(claim.remainingCents == 12500)
        claim.repayments.append(ClaimRepayment(cents: 12501, date: .now))

        #expect(!ReimbursementRules.isValid(claim))
        claim.repayments[1].cents = 12500
        #expect(claim.isPaid)
        #expect(ReimbursementRules.isValid(claim))
    }

    @Test func legacyStoreRetainsExpensesAndClaimsAcrossReopen() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "ledger.sqlite")
        let expense = Expense(
            title: "Lunch", cents: 1200, date: Calendar.current.startOfDay(for: .now), category: .food)
        let first = ExpenseStore(url: url)
        try await first.save(LedgerSnapshot(expenses: [expense]))
        var snapshot = try await ExpenseStore(url: url).load()

        #expect(snapshot.claims.isEmpty)
        let claim = ReimbursementClaim(
            title: "Lunch share", payer: "Alex", cents: 600, date: expense.date,
            repayments: [ClaimRepayment(cents: 200, date: expense.date)], expenseID: expense.id)
        snapshot.claims = [claim]
        try await first.save(snapshot)
        let restored = try await ExpenseStore(url: url).load()

        #expect(restored.expenses == [expense])
        #expect(restored.claims == [claim])
        snapshot.claims[0].repayments.append(ClaimRepayment(cents: 500, date: expense.date))
        do {
            try await first.save(snapshot)
            Issue.record("Overpayment should fail")
        } catch {}
        let unchanged = try await first.load()

        #expect(unchanged.claims == [claim])
    }

    @MainActor @Test func claimLifecycleSurvivesLegacyWritesAndRelaunch() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "ledger.sqlite")
        let model = LedgerViewModel(store: ExpenseStore(url: url))
        await model.load()
        let claim = ReimbursementClaim(title: "Hotel", payer: "Acme", cents: 20000, date: model.referenceDate)

        #expect(await model.saveClaim(claim))
        #expect(await model.recordRepayment(claimID: claim.id, cents: 7500, date: model.referenceDate))
        #expect(model.claims[0].remainingCents == 12500)
        for amount in [-1, 0, 12501] {
            #expect(await !model.recordRepayment(claimID: claim.id, cents: amount, date: model.referenceDate))
        }
        let tomorrow = try #require(Calendar.current.date(byAdding: .day, value: 1, to: model.referenceDate))

        #expect(await !model.recordRepayment(claimID: claim.id, cents: 100, date: tomorrow))
        var reduced = model.claims[0]
        reduced.cents = 7499
        #expect(await !model.saveClaim(reduced))
        #expect(await model.recordRepayment(claimID: claim.id, cents: 12500, date: model.referenceDate))
        #expect(model.claims[0].isPaid)
        let repayment = try #require(model.claims[0].repayments.last)

        #expect(await model.removeRepayment(claimID: claim.id, repaymentID: repayment.id))
        #expect(!model.claims[0].isPaid)
        #expect(await model.setBudget(100000))
        #expect(
            await model.saveBill(
                RecurringBill(
                    title: "Rent", cents: 10000, category: .home,
                    frequency: .monthly, anchorDate: model.referenceDate)))
        model.shiftMonth(2)

        #expect(model.claims[0].remainingCents == 12500)
        let restored = LedgerViewModel(store: ExpenseStore(url: url))
        await restored.load()

        #expect(restored.claims == model.claims)
        let readOnly = LedgerViewModel(store: ExpenseStore(url: url, readOnly: true))
        await readOnly.load()

        #expect(await !readOnly.recordRepayment(claimID: claim.id, cents: 100, date: readOnly.referenceDate))
        #expect(readOnly.claims == model.claims)
        #expect(await restored.deleteClaim(restored.claims[0]))
        #expect(restored.claims.isEmpty)
    }

    @Test func claimCivilDatesRebaseFromSavedZone() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let zone = try #require(TimeZone(secondsFromGMT: 14 * 3600))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 20)))
        let claim = ReimbursementClaim(
            title: "Travel", payer: "Acme", cents: 1000, date: day,
            dueDate: day, requestedDate: day, repayments: [ClaimRepayment(cents: 100, date: day)])
        let store = ExpenseStore(url: folder.appending(path: "ledger.sqlite"))
        try await store.save(LedgerSnapshot(claims: [claim], timeZone: zone))
        let restored = try await store.load()
        let expected = LedgerDate.rebased(day, from: zone, to: .current)

        #expect(restored.claims[0].date == expected)
        #expect(restored.claims[0].dueDate == expected)
        #expect(restored.claims[0].requestedDate == expected)
        #expect(restored.claims[0].repayments[0].date == expected)
    }
}
