import Foundation

/// Wall time identifies the local day; uptime is the only source of elapsed usage.
public struct UsageInstant: Equatable, Sendable {
    public let date: Date
    public let uptime: TimeInterval

    public init(date: Date, uptime: TimeInterval) {
        self.date = date
        self.uptime = uptime
    }
}

/// Persist this independently of account credentials. Active intervals never persist.
public struct DailyUsageState: Codable, Equatable, Sendable {
    public let dayStart: Date
    public let usedSeconds: TimeInterval

    public init(dayStart: Date, usedSeconds: TimeInterval) {
        self.dayStart = dayStart
        self.usedSeconds = usedSeconds
    }
}

public struct DailyUsageBudget: Sendable {
    public static let dailyLimitSeconds: TimeInterval = 300

    public private(set) var state: DailyUsageState
    private var lastRunningSample: UsageInstant?

    public var remainingSeconds: TimeInterval { Self.dailyLimitSeconds - state.usedSeconds }
    public var isRunning: Bool { lastRunningSample != nil }

    /// Time from the last accepted running sample until capture must stop, assuming
    /// no clock changes. Include tomorrow's quota when today's allowance reaches
    /// midnight, so an independent deadline cannot race the next accounting tick.
    /// This leaves the current day's UI allowance and persisted state unchanged.
    public func deadlineAllowanceSeconds(calendar: Calendar) -> TimeInterval {
        guard let sample = lastRunningSample, remainingSeconds > 0,
              let boundary = Self.day(containing: state.dayStart, calendar: calendar)?.end else { return 0 }
        let untilMidnight = boundary.timeIntervalSince(sample.date)
        guard untilMidnight.isFinite, untilMidnight > 0 else { return remainingSeconds }
        return remainingSeconds >= untilMidnight ? untilMidnight + Self.dailyLimitSeconds : remainingSeconds
    }

    public init(state saved: DailyUsageState?, now: UsageInstant, calendar: Calendar) {
        guard let today = Self.day(containing: now.date, calendar: calendar)?.start,
              Self.validUptime(now.uptime) else {
            // A malformed initial sample cannot establish a new allowance.
            let savedDay = saved.flatMap { Self.day(containing: $0.dayStart, calendar: calendar)?.start }
            state = .init(dayStart: savedDay ?? .distantFuture, usedSeconds: Self.dailyLimitSeconds)
            return
        }
        guard let saved else {
            state = .init(dayStart: today, usedSeconds: 0)
            return
        }
        guard let savedDay = Self.day(containing: saved.dayStart, calendar: calendar)?.start else {
            state = .init(dayStart: today, usedSeconds: Self.dailyLimitSeconds)
            return
        }
        if today > savedDay {
            state = .init(dayStart: today, usedSeconds: 0)
        } else {
            state = .init(dayStart: savedDay, usedSeconds: Self.validatedUsage(saved.usedSeconds))
        }
    }

    /// Returns true only when an active interval must stop because its quota was exhausted.
    @discardableResult
    public mutating func refresh(at now: UsageInstant, calendar: Calendar) -> Bool {
        guard Self.validUptime(now.uptime),
              let today = Self.day(containing: now.date, calendar: calendar)?.start else {
            return isRunning ? exhaust() : false
        }
        guard let previous = lastRunningSample else {
            if today > state.dayStart {
                state = .init(dayStart: today, usedSeconds: 0)
            }
            return false
        }
        guard now.uptime >= previous.uptime else { return exhaust() }
        var elapsed = now.uptime - previous.uptime
        guard elapsed.isFinite else { return exhaust() }
        var cursor = previous.date

        // Process crossed days in order so a delayed tick cannot conceal an earlier
        // exhaustion. A normal interval can reach at most the following day's quota.
        while today > state.dayStart {
            guard let nextDay = Self.day(containing: state.dayStart, calendar: calendar)?.end,
                  nextDay > state.dayStart else { return exhaust() }
            let boundary = min(nextDay, today)
            let beforeBoundary = max(0, boundary.timeIntervalSince(cursor))
            guard beforeBoundary.isFinite else { return exhaust() }

            if elapsed < beforeBoundary {
                // The wall clock advanced farther than monotonic time. Charge every
                // observed second before accepting the later calendar day.
                if charge(elapsed) { return true }
                state = .init(dayStart: today, usedSeconds: 0)
                lastRunningSample = now
                return false
            }
            if remainingSeconds < beforeBoundary { return exhaust() }
            elapsed -= beforeBoundary
            state = .init(dayStart: boundary, usedSeconds: 0)
            cursor = boundary
        }

        if charge(elapsed) { return true }
        lastRunningSample = now
        return false
    }

    /// Call only after capture has actually started. Repeated begin never loses usage.
    @discardableResult
    public mutating func begin(at now: UsageInstant, calendar: Calendar) -> Bool {
        guard Self.validUptime(now.uptime), Self.day(containing: now.date, calendar: calendar) != nil else {
            if isRunning { _ = exhaust() }
            return false
        }
        guard !refresh(at: now, calendar: calendar), remainingSeconds > 0 else { return false }
        lastRunningSample = now
        return true
    }

    /// Settle synchronously on Pause, Stop, logout and errors, before async cleanup.
    @discardableResult
    public mutating func end(at now: UsageInstant, calendar: Calendar) -> Bool {
        let exhausted = refresh(at: now, calendar: calendar)
        lastRunningSample = nil
        return exhausted
    }

    private mutating func charge(_ seconds: TimeInterval) -> Bool {
        if seconds >= remainingSeconds { return exhaust() }
        state = .init(dayStart: state.dayStart, usedSeconds: state.usedSeconds + seconds)
        return false
    }

    private mutating func exhaust() -> Bool {
        state = .init(dayStart: state.dayStart, usedSeconds: Self.dailyLimitSeconds)
        lastRunningSample = nil
        return true
    }

    private static func validUptime(_ uptime: TimeInterval) -> Bool {
        uptime.isFinite && uptime >= 0
    }

    private static func validatedUsage(_ seconds: TimeInterval) -> TimeInterval {
        guard seconds.isFinite, seconds >= 0 else { return dailyLimitSeconds }
        return min(seconds, dailyLimitSeconds)
    }

    private static func day(containing date: Date, calendar: Calendar) -> DateInterval? {
        guard date.timeIntervalSinceReferenceDate.isFinite,
              date >= .distantPast, date <= .distantFuture,
              let interval = calendar.dateInterval(of: .day, for: date),
              interval.start.timeIntervalSinceReferenceDate.isFinite,
              interval.end.timeIntervalSinceReferenceDate.isFinite,
              interval.duration.isFinite, interval.duration > 0 else { return nil }
        return interval
    }
}
