//
//  ViewModelTaskScopeTests.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/13/26.
//

import Testing

@testable import ExpenseCore

/// Exercises feature task ownership, callback delivery, and cancellation independently of Vision.
@MainActor
struct ViewModelTaskScopeTests {
    private struct Failure: Error {}

    @Test func routesSuccessAndFailureWithoutCancellingOtherWork() async {
        let scope = ViewModelTaskScope()
        var received: Int?
        var failed = false
        let failure = Task.scoped(
            to: scope,
            operation: { () throws -> Int in throw Failure() },
            onSuccess: { _ in Issue.record("A failed operation delivered success") },
            onFailure: { failed = $0 is Failure }
        )
        let success = Task.scoped(
            to: scope,
            operation: { 42 },
            onSuccess: { received = $0 },
            onFailure: { _ in Issue.record("A successful operation delivered failure") }
        )
        await failure.value
        await success.value

        #expect(failed)
        #expect(received == 42)
        scope.cancelAll()

        #expect(!success.isCancelled)
        #expect(!failure.isCancelled)
    }

    @Test func cancellationErrorSkipsCallbacks() async {
        let scope = ViewModelTaskScope()
        let task = Task.scoped(
            to: scope,
            operation: { () throws -> Int in throw CancellationError() },
            onSuccess: { _ in Issue.record("Cancellation delivered success") },
            onFailure: { _ in Issue.record("Cancellation delivered failure") }
        )
        await task.value
    }

    @Test func cancelAllCancelsHandlesAndScopeCanBeReused() async {
        let scope = ViewModelTaskScope()
        let first = Task.scoped(to: scope) { try? await Task.sleep(for: .seconds(60)) }
        let second = Task.scoped(to: scope) { try? await Task.sleep(for: .seconds(60)) }
        scope.cancelAll()

        #expect(first.isCancelled)
        #expect(second.isCancelled)
        await first.value
        await second.value
        var completed = false
        let next = Task.scoped(to: scope) { completed = true }
        await next.value

        #expect(completed)
        #expect(!next.isCancelled)
    }

    @Test func releasingScopeCancelsOutstandingTask() async {
        var scope: ViewModelTaskScope? = ViewModelTaskScope()
        weak var releasedScope = scope
        let task = Task.scoped(to: scope!) { try? await Task.sleep(for: .seconds(60)) }
        scope = nil
        #expect(releasedScope == nil)
        #expect(task.isCancelled)
        await task.value
    }
}
