import Foundation

/// The active epoch owns both PCM permission and its independent silence deadline.
/// `now` and `onExpire` must never call back into this gate. Expiration runs under
/// the lock so invalidate/new activation cannot return before old-peer muting ends.
final class UsageDeadlineGate: @unchecked Sendable {
    private struct Record {
        let epoch: String
        var deadline: TimeInterval?
        var onExpire: (@Sendable () -> Void)?
    }

    private let lock = NSLock()
    private let now: @Sendable () -> TimeInterval
    private let automaticTimer: Bool
    private let timerQueue = DispatchQueue(label: "pl.fielvio.captionvoxmobile.usage-deadline")
    private var record: Record?
    private var timer: DispatchSourceTimer?

    init(now: @escaping @Sendable () -> TimeInterval, automaticTimer: Bool = true) {
        self.now = now
        self.automaticTimer = automaticTimer
    }

    deinit { timer?.cancel() }

    func activate(epoch: String, remainingSeconds: Double, onExpire: @escaping @Sendable () -> Void) {
        lock.withLock {
            if record?.epoch == epoch {
                refreshLocked(epoch: epoch, remainingSeconds: remainingSeconds, renewedDay: false)
                return
            }
            cancelTimerLocked()
            let sample = now()
            record = Record(epoch: epoch, deadline: sample, onExpire: onExpire)
            guard let deadline = Self.deadline(now: sample, remaining: remainingSeconds) else {
                expireLocked()
                return
            }
            record?.deadline = deadline
            if automaticTimer {
                let source = DispatchSource.makeTimerSource(queue: timerQueue)
                source.setEventHandler { [weak self] in self?.timerFired(epoch: epoch) }
                timer = source
                scheduleTimerLocked(now: sample)
                source.resume()
            }
        }
    }

    /// Only an explicit calendar renewal may move a live deadline later.
    /// An expired or invalidated epoch always stays closed.
    func refresh(epoch: String, remainingSeconds: Double, renewedDay: Bool = false) {
        lock.withLock {
            refreshLocked(epoch: epoch, remainingSeconds: remainingSeconds, renewedDay: renewedDay)
        }
    }

    func permitsInput(epoch: String) -> Bool {
        lock.withLock { permitsInputLocked(epoch: epoch, sample: now()) }
    }

    func invalidate() {
        lock.withLock {
            record?.deadline = nil
            record?.onExpire = nil
            cancelTimerLocked()
        }
    }

    private func refreshLocked(epoch: String, remainingSeconds: Double, renewedDay: Bool) {
        let sample = now()
        guard permitsInputLocked(epoch: epoch, sample: sample), let oldDeadline = record?.deadline else { return }
        guard let proposed = Self.deadline(now: sample, remaining: remainingSeconds) else {
            expireLocked()
            return
        }
        record?.deadline = renewedDay ? proposed : min(oldDeadline, proposed)
        scheduleTimerLocked(now: sample)
    }

    private func permitsInputLocked(epoch: String, sample: TimeInterval) -> Bool {
        guard record?.epoch == epoch, let deadline = record?.deadline else { return false }
        guard sample.isFinite, sample >= 0, sample < deadline else {
            expireLocked()
            return false
        }
        return true
    }

    private func timerFired(epoch: String) {
        lock.withLock {
            let sample = now()
            // A cancelled/queued timer may run after activation or renewal. Inspect
            // the current record rather than trusting the timer's former deadline.
            if permitsInputLocked(epoch: epoch, sample: sample) {
                scheduleTimerLocked(now: sample)
            }
        }
    }

    private func expireLocked() {
        let callback = record?.onExpire
        record?.deadline = nil
        record?.onExpire = nil
        cancelTimerLocked()
        callback?()
    }

    private func scheduleTimerLocked(now sample: TimeInterval) {
        guard let timer, let deadline = record?.deadline else { return }
        // Bound the integer conversion for arbitrary finite injected clocks. An
        // early wakeup rechecks the same deadline and schedules the remaining time.
        let nanoseconds = min(max(0, deadline - sample) * 1_000_000_000, Double(Int.max / 2))
        timer.schedule(deadline: .now() + .nanoseconds(Int(nanoseconds)), leeway: .milliseconds(1))
    }

    private func cancelTimerLocked() {
        timer?.cancel()
        timer = nil
    }

    private static func deadline(now sample: TimeInterval, remaining: TimeInterval) -> TimeInterval? {
        guard sample.isFinite, sample >= 0, remaining.isFinite, remaining > 0 else { return nil }
        let deadline = sample + remaining
        guard deadline.isFinite, deadline > sample else { return nil }
        return deadline
    }
}
