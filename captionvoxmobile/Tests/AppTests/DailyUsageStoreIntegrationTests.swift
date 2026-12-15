import XCTest
@testable import FielvioVox

final class DailyUsageStoreIntegrationTests: XCTestCase {
    func testUsagePersistsAcrossStoreInstancesAndCorruptionIsNotFreshAllowance() throws {
        let suite = "cvx-usage-store-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertNil(try DailyUsageStore(defaults: defaults).load())
        let state = DailyUsageState(dayStart: Date(timeIntervalSince1970: 1_700_000_000), usedSeconds: 137.25)
        try DailyUsageStore(defaults: defaults).save(state)
        XCTAssertEqual(try DailyUsageStore(defaults: UserDefaults(suiteName: suite)!).load(), state)
        defaults.set(Data("broken record".utf8), forKey: "CaptionVoxMobile.dailyUsage.v1")
        XCTAssertThrowsError(try DailyUsageStore(defaults: defaults).load())
    }
}
