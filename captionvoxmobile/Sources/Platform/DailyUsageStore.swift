import Foundation

protocol MobileUsageStore {
    func load() throws -> DailyUsageState?
    func save(_ state: DailyUsageState) throws
}

/// Device-local usage is separate from account credentials and user preferences.
/// Signing out never removes this record.
struct DailyUsageStore: MobileUsageStore {
    private let defaults: UserDefaults
    private let key = "CaptionVoxMobile.dailyUsage.v1"
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() throws -> DailyUsageState? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try JSONDecoder().decode(DailyUsageState.self, from: data)
    }

    func save(_ state: DailyUsageState) throws {
        defaults.set(try JSONEncoder().encode(state), forKey: key)
    }
}
