import Foundation

/// One cancellation-independent cleanup task and one evidence record per session.
/// Provider confirmation and the reason for stopping are different facts.
@MainActor
final class MobileSessionClosure {
    final class Record {
        let identity: SessionIdentity
        private(set) var primaryFailure: String?
        var captureStopped = false
        var captureCleanupPending = false
        var inputDrained = false
        var inputDrainAttempted = false
        var mediaClosed = false
        var providerStartAttempted = false
        var providerReceipt: [String: JSONValue]?
        var requestFailure: String?
        var audioFailure: String?
        var localCleanupPending: Bool { captureCleanupPending || audioFailure != nil }
        fileprivate var task: Task<Void, Never>?
        fileprivate var attemptFinished = false

        init(identity: SessionIdentity) { self.identity = identity }
        func noteFailure(_ code: String?) {
            if primaryFailure == nil { primaryFailure = code }
        }
        var failureCode: String? {
            if captureCleanupPending { return "CAPTURE_STOP_NOT_CONFIRMED" }
            if let primaryFailure { return primaryFailure }
            if let audioFailure { return audioFailure }
            // Cancelling local preparation before any provider request needs no
            // remote receipt. After a request was attempted, evidence stays strict.
            guard providerStartAttempted else { return nil }
            // An asynchronous receipt can win a race against a failed RPC waiter.
            if providerReceipt == nil, requestFailure != nil { return "CLOSE_NOT_CONFIRMED" }
            return CloseEvidence.isComplete(providerReceipt ?? [:], inputDrained: inputDrained) ? nil : "CLOSE_INCOMPLETE"
        }
    }
    private(set) var current: Record?

    func begin(_ identity: SessionIdentity) { current = Record(identity: identity) }
    func reset() { current = nil }
    func noteFailure(_ code: String?, for identity: SessionIdentity) {
        guard let record = current, record.identity == identity,
              !record.attemptFinished || record.localCleanupPending else { return }
        record.noteFailure(code)
    }
    func run(_ identity: SessionIdentity, failure: String?,
             operation: @escaping @MainActor (Record) async -> Void) async {
        guard let record = current, record.identity == identity else { return }
        if record.attemptFinished && !record.localCleanupPending { return }
        record.noteFailure(failure)
        // Only failed local cleanup can be explicitly retried. A completed
        // epoch never starts provider cleanup again because of a late Start catch.
        if record.attemptFinished && record.localCleanupPending {
            record.task = nil; record.attemptFinished = false
        }
        if record.task == nil {
            record.task = Task { @MainActor in
                await operation(record)
                record.attemptFinished = true
            }
        }
        await record.task?.value
    }
}
