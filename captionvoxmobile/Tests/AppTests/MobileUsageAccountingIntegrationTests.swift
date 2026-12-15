import XCTest
@testable import FielvioVox

@MainActor
final class MobileUsageAccountingIntegrationTests: XCTestCase {
    func testFullEditionNeverTouchesUsageStorageOrClock() throws {
        let fixture = UsageAccountingFixture()
        defer { fixture.clean() }
        fixture.store.failLoad = true; fixture.store.failSave = true
        let usage = fixture.make(.full)
        XCTAssertFalse(try usage.begin())
        XCTAssertFalse(try usage.refresh())
        XCTAssertFalse(try usage.end())
        XCTAssertEqual(usage.remainingSeconds, 300)
        XCTAssertFalse(usage.unavailable)
        XCTAssertFalse(usage.isRunning)
        XCTAssertNil(usage.dayStart)
        XCTAssertEqual(usage.deadlineAllowance, 0)
        XCTAssertEqual(fixture.store.loads, 0)
        XCTAssertEqual(fixture.store.saves, 0)
        XCTAssertEqual(fixture.clock.reads, 0)
    }

    func testLiteBillsOnlyCapturedIntervalsAndRestoresSettledUsageAfterRestart() throws {
        let fixture = UsageAccountingFixture()
        defer { fixture.clean() }
        let usage = fixture.make()
        fixture.clock.advance(20)
        XCTAssertFalse(try usage.refresh())
        XCTAssertEqual(usage.remainingSeconds, 300)
        XCTAssertFalse(try usage.begin())
        fixture.clock.advance(12.25)
        XCTAssertFalse(try usage.refresh())
        XCTAssertEqual(usage.remainingSeconds, 288)
        XCTAssertTrue(usage.isRunning)
        fixture.clock.advance(7.75)
        XCTAssertFalse(try usage.end())
        XCTAssertEqual(usage.remainingSeconds, 280)
        XCTAssertFalse(usage.isRunning)
        fixture.clock.advance(200)
        XCTAssertFalse(try usage.refresh())
        XCTAssertEqual(usage.remainingSeconds, 280)
        let restarted = fixture.make()
        XCTAssertEqual(restarted.remainingSeconds, 280)
        XCTAssertFalse(restarted.isRunning)
        XCTAssertEqual(try fixture.store.persisted().load()?.usedSeconds, 20)
    }

    func testSessionAcrossMidnightPersistsOnlyTheNewDaysInterval() throws {
        let fixture = UsageAccountingFixture(secondsBeforeMidnight: 10)
        defer { fixture.clean() }
        let usage = fixture.make()
        let originalDay = try XCTUnwrap(usage.dayStart)
        XCTAssertFalse(try usage.begin())
        XCTAssertEqual(usage.deadlineAllowance, 310)
        fixture.clock.advance(20)
        XCTAssertFalse(try usage.refresh())
        XCTAssertEqual(usage.dayStart, originalDay.addingTimeInterval(86_400))
        XCTAssertEqual(usage.remainingSeconds, 290)
        fixture.clock.advance(5)
        XCTAssertFalse(try usage.end())
        let saved = try XCTUnwrap(fixture.store.persisted().load())
        XCTAssertEqual(saved.dayStart, usage.dayStart)
        XCTAssertEqual(saved.usedSeconds, 15)
        XCTAssertEqual(fixture.make().remainingSeconds, 285)
    }

    func testExhaustionSurvivesRestartAndNextDayRefreshRenewsTheBudget() throws {
        let fixture = UsageAccountingFixture()
        defer { fixture.clean() }
        try fixture.store.save(DailyUsageState(dayStart: fixture.dayStart, usedSeconds: 295))
        let usage = fixture.make()
        XCTAssertFalse(try usage.begin())
        fixture.clock.advance(6)
        XCTAssertTrue(try usage.refresh())
        XCTAssertEqual(usage.remainingSeconds, 0)
        XCTAssertFalse(usage.isRunning)
        XCTAssertTrue(try fixture.make().begin())
        XCTAssertEqual(try fixture.store.persisted().load()?.usedSeconds, 300)
        fixture.clock.advance(86_400)
        XCTAssertFalse(try usage.refresh())
        XCTAssertEqual(usage.remainingSeconds, 300)
        XCTAssertEqual(try fixture.store.persisted().load()?.usedSeconds, 0)
    }

    func testCorruptReadAndFailedWritesRemainUnavailableInsteadOfGrantingAllowance() throws {
        for failure in ["load", "initial-save", "begin", "refresh", "end"] {
            let fixture = UsageAccountingFixture()
            defer { fixture.clean() }
            if failure == "load" {
                fixture.defaults.set(Data("corrupt usage".utf8), forKey: "CaptionVoxMobile.dailyUsage.v1")
            }
            if failure == "initial-save" { fixture.store.failSave = true }
            let usage = fixture.make()
            if ["begin", "refresh", "end"].contains(failure) {
                if failure == "begin" { fixture.clock.advance(86_400) }
                else {
                    XCTAssertFalse(try usage.begin())
                    fixture.clock.advance(10)
                }
                fixture.store.failSave = true
                XCTAssertThrowsError(try failure == "begin" ? usage.begin() : failure == "refresh" ? usage.refresh() : usage.end()) {
                    XCTAssertEqual(($0 as? RuntimeFailure)?.code, "LITE_USAGE_UNAVAILABLE")
                }
            }
            XCTAssertTrue(usage.unavailable, failure)
            XCTAssertEqual(usage.remainingSeconds, 0, failure)
            XCTAssertFalse(usage.isRunning, failure)
            fixture.store.failSave = false
            fixture.clock.advance(86_400)
            XCTAssertThrowsError(try usage.begin())
            XCTAssertThrowsError(try usage.refresh())
            XCTAssertThrowsError(try usage.end())
            XCTAssertTrue(usage.unavailable, failure)
        }
    }
}

@MainActor
private final class UsageAccountingFixture {
    let suite = "cvx-accounting-\(UUID().uuidString)"
    let defaults: UserDefaults
    let store: AccountingStore
    let clock: AccountingClock
    let dayStart = Date(timeIntervalSince1970: 1_700_006_400)
    let calendar: Calendar

    init(secondsBeforeMidnight: TimeInterval? = nil) {
        defaults = UserDefaults(suiteName: suite)!
        store = AccountingStore(defaults: defaults)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = calendar
        let offset = secondsBeforeMidnight.map { 86_400 - $0 } ?? 3_600
        let date = dayStart.addingTimeInterval(offset)
        clock = AccountingClock(UsageInstant(date: date, uptime: 1_000))
    }

    func make(_ edition: MobileReleaseConfiguration.Edition = .lite) -> MobileUsageAccounting {
        MobileUsageAccounting(edition: edition, store: store, now: { [clock] in clock.sample() },
                              calendar: { [calendar] in calendar })
    }
    func clean() { defaults.removePersistentDomain(forName: suite) }
}

private final class AccountingStore: MobileUsageStore {
    let defaults: UserDefaults
    var loads = 0
    var saves = 0
    var failLoad = false
    var failSave = false
    init(defaults: UserDefaults) { self.defaults = defaults }
    func persisted() -> DailyUsageStore { DailyUsageStore(defaults: defaults) }
    func load() throws -> DailyUsageState? {
        loads += 1
        if failLoad { throw RuntimeFailure(code: "CONTROLLED_READ_FAILURE") }
        return try persisted().load()
    }
    func save(_ state: DailyUsageState) throws {
        saves += 1
        if failSave { throw RuntimeFailure(code: "CONTROLLED_WRITE_FAILURE") }
        try persisted().save(state)
    }
}

private final class AccountingClock: @unchecked Sendable {
    private let lock = NSLock()
    private var instant: UsageInstant
    private var readCount = 0
    init(_ instant: UsageInstant) { self.instant = instant }
    var reads: Int { lock.withLock { readCount } }
    func sample() -> UsageInstant { lock.withLock { readCount += 1; return instant } }
    func advance(_ seconds: TimeInterval) {
        lock.withLock { instant = UsageInstant(date: instant.date.addingTimeInterval(seconds), uptime: instant.uptime + seconds) }
    }
}
