import Foundation

/// Owns daily accounting and persistence, independently of session epochs and media gates.
@MainActor
final class MobileUsageAccounting {
    private let edition: MobileReleaseConfiguration.Edition
    private let store: any MobileUsageStore
    private let now: @Sendable () -> UsageInstant
    private let calendar: () -> Calendar
    private var budget: DailyUsageBudget?
    private var lastSaved: DailyUsageState?

    private(set) var unavailable = false
    var remainingSeconds: Int {
        unavailable ? 0 : Int(ceil(budget?.remainingSeconds ?? DailyUsageBudget.dailyLimitSeconds))
    }
    var isRunning: Bool { !unavailable && budget?.isRunning == true }
    var dayStart: Date? { budget?.state.dayStart }
    var deadlineAllowance: TimeInterval {
        guard !unavailable, let budget else { return 0 }
        return budget.deadlineAllowanceSeconds(calendar: calendar())
    }

    init(edition: MobileReleaseConfiguration.Edition, store: any MobileUsageStore,
         now: @escaping @Sendable () -> UsageInstant, calendar: @escaping () -> Calendar) {
        self.edition = edition; self.store = store; self.now = now; self.calendar = calendar
        guard edition == .lite else { return }
        do {
            let saved = try store.load()
            lastSaved = saved
            budget = DailyUsageBudget(state: saved, now: now(), calendar: calendar())
            try persist()
        } catch { unavailable = true }
    }

    /// Returns whether an active interval exhausted its allowance.
    @discardableResult
    func refresh() throws -> Bool {
        try update { $0.refresh(at: $1, calendar: $2) }
    }

    /// Call after capture starts. Returns true when no interval could start.
    @discardableResult
    func begin() throws -> Bool {
        try update { !$0.begin(at: $1, calendar: $2) }
    }

    /// Settle synchronously before the facade begins asynchronous cleanup.
    @discardableResult
    func end() throws -> Bool {
        try update { $0.end(at: $1, calendar: $2) }
    }

    private func update(_ mutation: (inout DailyUsageBudget, UsageInstant, Calendar) -> Bool) throws -> Bool {
        guard edition == .lite else { return false }
        guard !unavailable, var updated = budget else { throw RuntimeFailure(code: "LITE_USAGE_UNAVAILABLE") }
        let exhausted = mutation(&updated, now(), calendar())
        budget = updated
        do { try persist() }
        catch {
            unavailable = true
            throw RuntimeFailure(code: "LITE_USAGE_UNAVAILABLE")
        }
        return exhausted
    }

    private func persist() throws {
        guard let state = budget?.state, state != lastSaved else { return }
        try store.save(state)
        lastSaved = state
    }
}
