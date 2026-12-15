import XCTest
@testable import FielvioVox

/// Production model, real resources/preferences, controlled asynchronous endpoint boundaries.
@MainActor
final class MobileSessionLifecycleIntegrationTests: XCTestCase {
    func testEarlyProviderReadyStillRequiresConnectionAndChannel() async throws {
        for sideband in [false, true] {
            let fixture = try LifecycleFixture()
            defer { fixture.model.stopSession(pause: false); fixture.clean() }
            let ready: [String: JSONValue] = ["type": .string("session.started"),
                "session": .object(["id": .string("controlled-early-session")])]
            fixture.media.answerEvents = []
            if sideband { fixture.runtime.startPayload = ready }
            else { fixture.media.createEvents = [try dataEvent(ready)] }
            fixture.model.start()
            try await fixture.wait { fixture.media.answers == 1 }
            XCTAssertEqual(fixture.capture.starts, 0)
            fixture.media.emit(["type": .string("connection"), "detail": .string("connected")])
            try await Task.sleep(for: .milliseconds(20))
            XCTAssertEqual(fixture.capture.starts, 0, "Provider and RTC alone cannot open capture")
            fixture.media.emit(["type": .string("channel"), "detail": .string("open")])
            try await fixture.wait { fixture.model.statusKey == .listening }
            XCTAssertEqual(fixture.capture.starts, 1)
            fixture.model.stopSession(pause: false)
            try await fixture.wait { !fixture.model.active }
            XCTAssertNil(fixture.model.errorCode)
        }
    }

    func testInvalidOrClosedNativeEventsFailBeforeCaptureDespiteLateReady() async throws {
        let cases: [([String: JSONValue], String)] = [
            (["type": .string("data"), "event": .string("{controlled-private")], "RTC_EVENT_INVALID"),
            (["type": .string("data"), "event": .number(1)], "RTC_EVENT_INVALID"),
            (try dataEvent(["type": .string("session.updated")]), "LIVE_READINESS_EVENT_INVALID"),
            (try dataEvent(["type": .string("session.closed")]), "LIVE_CLOSED_UNEXPECTEDLY"),
            (["type": .string("error"), "code": .string("RTC_NATIVE_EVENT_INVALID")], "RTC_NATIVE_EVENT_INVALID"),
            (["type": .string("connection"), "detail": .string("closed")], "RTC_DISCONNECTED"),
            (["type": .string("channel"), "detail": .string("closed")], "RTC_CHANNEL_CLOSED"),
            (["type": .string("channel"), "detail": .string("3")], "RTC_CHANNEL_CLOSED")
        ]
        for (event, expected) in cases {
            let fixture = try LifecycleFixture()
            defer { fixture.model.stopSession(pause: false); fixture.clean() }
            fixture.media.answerEvents = [event] + LifecycleMedia.readyEvents
            fixture.model.start()
            try await fixture.wait { !fixture.model.active }
            XCTAssertEqual(fixture.model.errorCode, expected)
            XCTAssertEqual(fixture.capture.starts, 0)
            XCTAssertEqual(fixture.media.inputStarts, 0)
            XCTAssertTrue(fixture.media.muted)
            XCTAssertEqual(fixture.runtime.stops, 1)
        }
    }

    func testInvalidOrClosedSidebandReadinessFailsBeforeCapture() async throws {
        for (payload, expected): ([String: JSONValue], String) in [
            (["type": .string("session.started"), "session": .object(["id": .string("")])], "LIVE_READINESS_EVENT_INVALID"),
            (["type": .string("session.closed")], "LIVE_CLOSED_UNEXPECTEDLY")
        ] {
            let fixture = try LifecycleFixture()
            defer { fixture.model.stopSession(pause: false); fixture.clean() }
            fixture.runtime.startPayload = payload
            fixture.model.start()
            try await fixture.wait { !fixture.model.active }
            XCTAssertEqual(fixture.model.errorCode, expected)
            XCTAssertEqual(fixture.capture.starts, 0)
            XCTAssertTrue(fixture.media.muted)
        }
    }

    func testLateReadinessAfterStopAndOldEpochCannotReopenCapture() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.model.stopSession(pause: false); fixture.clean() }
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        let oldIdentity = fixture.runtime.currentIdentity
        fixture.model.stopSession(pause: false)
        for event in LifecycleMedia.readyEvents { fixture.media.emit(event) }
        fixture.media.emit(["type": .string("data"), "event": .string("{late-invalid")])
        fixture.runtime.emitPayload(["type": .string("session.updated"),
            "session": .object(["id": .string("controlled-late-session")])])
        fixture.runtime.emitClosed(complete: true)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.capture.starts, 1)
        XCTAssertFalse(fixture.capture.running)

        fixture.media.answerEvents = []
        fixture.model.start()
        try await fixture.wait { fixture.media.answers == 2 }
        for event in LifecycleMedia.readyEvents { fixture.media.emit(event, generation: 0) }
        fixture.runtime.emitPayload(["type": .string("session.started"),
            "session": .object(["id": .string("controlled-old-session")])], identity: oldIdentity)
        fixture.runtime.emitClosed(complete: true, identity: oldIdentity)
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(fixture.capture.starts, 1, "Old media and runtime epochs cannot ready the new run")
        XCTAssertTrue(fixture.model.active)
        XCTAssertNil(fixture.model.errorCode)
        for event in LifecycleMedia.readyEvents { fixture.media.emit(event) }
        try await fixture.wait { fixture.model.statusKey == .listening }
        XCTAssertEqual(fixture.capture.starts, 2)
        fixture.media.emit(["type": .string("channel"), "detail": .string("closed")])
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.model.errorCode, "RTC_CHANNEL_CLOSED")
        XCTAssertFalse(fixture.capture.running)
    }

    private func dataEvent(_ payload: [String: JSONValue]) throws -> [String: JSONValue] {
        ["type": .string("data"), "event": .string(String(decoding: try JSONEncoder().encode(payload), as: UTF8.self))]
    }

    func testTerminalBeforeFailedStartReplyPreservesOriginalRPCFailure() async throws {
        for code in ["LIVE_CREATE_UNCERTAIN", "SIDEBAND_CONNECT_FAILED", "LIVE_CREATE_REJECTED"] {
            let fixture = try LifecycleFixture()
            defer { fixture.clean() }
            fixture.runtime.terminalBeforeStartReply = true
            fixture.runtime.startFailureCode = code
            fixture.model.start()
            try await fixture.wait { !fixture.model.active }
            XCTAssertEqual(fixture.model.errorCode, code, "A terminal notification must not cancel and mask its pending startup reply")
            XCTAssertFalse(fixture.capture.running)
            XCTAssertEqual(fixture.runtime.stops, 0, "The cached terminal receipt is retained for cleanup")
        }
    }

    func testTerminalBeforeSuccessfulStartReplyStillFailsAndNeverStartsCapture() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.runtime.terminalBeforeStartReply = true
        fixture.model.start()
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.model.errorCode, "LIVE_CLOSED_UNEXPECTEDLY")
        XCTAssertFalse(fixture.capture.running)
        XCTAssertEqual(fixture.runtime.stops, 0)
    }

    func testTerminalAfterSuccessfulStartupStillFailsImmediately() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.runtime.emitClosed(complete: true)
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.model.errorCode, "LIVE_CLOSED_UNEXPECTEDLY")
        XCTAssertFalse(fixture.capture.running)
        XCTAssertEqual(fixture.runtime.stops, 0)
    }

    func testStopBeforePreparationBeginsOnlyClosesLocalResources() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.model.start()
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.model.statusKey, .completed)
        XCTAssertEqual(fixture.runtime.starts, 0)
        XCTAssertEqual(fixture.runtime.stops, 0)
        XCTAssertFalse(fixture.capture.running)
        XCTAssertTrue(fixture.media.muted)
        try await assertNextSessionWorks(fixture)
    }

    func testStopDuringCredentialRefreshDoesNotRequestProviderClosure() async throws {
        let fixture = try LifecycleFixture(staleCredentials: true)
        defer { fixture.clean() }
        fixture.runtime.delayRefresh = true
        fixture.model.start()
        try await fixture.wait { fixture.runtime.refreshes == 1 }
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.runtime.starts, 0)
        XCTAssertEqual(fixture.runtime.stops, 0)
        XCTAssertEqual(fixture.media.creates, 0)
        fixture.runtime.delayRefresh = false
        try await assertNextSessionWorks(fixture)
    }

    func testStopWhileWaitingForOfferDoesNotRequestProviderClosure() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.media.emitOffer = false
        fixture.model.start()
        try await fixture.wait { fixture.media.creates == 1 }
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.runtime.starts, 0)
        XCTAssertEqual(fixture.runtime.stops, 0)
        XCTAssertFalse(fixture.capture.running)
        fixture.media.emitOffer = true
        try await assertNextSessionWorks(fixture)
    }

    private func assertNextSessionWorks(_ fixture: LifecycleFixture) async throws {
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        XCTAssertTrue(fixture.capture.running)
        XCTAssertNil(fixture.model.errorCode)
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
    }

    func testProviderReceiptDuringFailedStopRPCStillConfirmsClosure() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.runtime.stopBehavior = .receiptThenFailure
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.model.statusKey, .completed)
        XCTAssertEqual(fixture.runtime.stops, 1)
        XCTAssertTrue(fixture.media.muted)
        XCTAssertFalse(fixture.capture.running)
    }

    func testFailureDuringDrainIsPreservedInsteadOfReportingCompletion() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.runtime.stopBehavior = .failureDuringDrain
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.model.stopSession(pause: true)
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.model.errorCode, "LIVE_PROVIDER_FAILED")
        XCTAssertFalse(fixture.model.paused)
        XCTAssertEqual(fixture.runtime.stops, 1)
    }

    func testStopAndLogoutShareCleanupBeforeDeletingCredentials() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.model.stopSession(pause: true)
        fixture.model.signOut()
        try await fixture.wait { !fixture.model.signOutBusy && !fixture.model.active }
        XCTAssertEqual(fixture.runtime.stops, 1)
        XCTAssertFalse(fixture.runtime.stopWasCancelled)
        XCTAssertEqual(fixture.credentials.clears, 1)
        XCTAssertFalse(fixture.model.signedIn)
        XCTAssertFalse(fixture.model.paused)
        XCTAssertEqual(fixture.model.original, "")
        XCTAssertEqual(fixture.model.translated, "")
        XCTAssertTrue(fixture.media.muted)
    }

    func testCancelledPreparationDoesNotCancelCleanupOrOpenCaptureLater() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.runtime.delayStart = true
        fixture.model.start()
        try await fixture.wait { fixture.runtime.starts == 1 }
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertFalse(fixture.runtime.stopWasCancelled)
        XCTAssertEqual(fixture.runtime.stops, 1)
        XCTAssertFalse(fixture.capture.running)
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertTrue(fixture.media.muted)
    }

    func testLateCancelledStartCannotCloseTheNextSession() async throws {
        let fixture = try LifecycleFixture()
        defer { fixture.clean() }
        fixture.runtime.holdStart = true
        fixture.model.start()
        try await fixture.wait { fixture.runtime.hasHeldStart }
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.runtime.stops, 1)
        fixture.runtime.holdStart = false
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.runtime.finishHeldStart()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(fixture.model.active)
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.runtime.stops, 1)
        XCTAssertTrue(fixture.capture.running)
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertEqual(fixture.runtime.stops, 2)
    }
}

@MainActor
private final class LifecycleFixture {
    let runtime = LifecycleRuntime()
    let capture = LifecycleCapture()
    let media = LifecycleMedia()
    let credentials = LifecycleCredentials()
    let model: MobileModel
    private let suite = "cvx-lifecycle-\(UUID().uuidString)"
    private let defaults: UserDefaults
    init(staleCredentials: Bool = false) throws {
        defaults = UserDefaults(suiteName: suite)!
        if staleCredentials { credentials.savedAt = Date().addingTimeInterval(-1_000) }
        var services = MobileServices(runtime: runtime, media: media, capture: capture,
            audioSession: LifecycleAudio(), credentials: credentials,
            runtimeAvailable: true, mediaAvailable: true, captureSupported: { true },
            resources: { (try MobileResources.read("languages", as: LanguageRegistry.self),
                          try MobileResources.read("prompts", as: PromptCatalog.self)) })
        services.automaticUsageUpdates = false
        var allowed = MobilePreferences()
        allowed.audioConsentVersion = MobilePreferences.currentAudioConsentVersion
        let store = MobilePreferenceStore(defaults: defaults)
        store.save(allowed)
        model = MobileModel(services: services, preferenceStore: store)
    }
    func clean() { defaults.removePersistentDomain(forName: suite) }
    func wait(_ condition: @escaping () -> Bool) async throws {
        for _ in 0..<300 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Production lifecycle did not settle")
    }
}

private final class LifecycleRuntime: MobileRuntime, @unchecked Sendable {
    enum StopBehavior { case success, receiptThenFailure, failureDuringDrain }
    var stopBehavior = StopBehavior.success
    var delayStart = false
    var terminalBeforeStartReply = false
    var startFailureCode: String?
    var startPayload: [String: JSONValue]?
    var delayRefresh = false
    var refreshes = 0
    var holdStart = false
    private var heldStart: CheckedContinuation<Void, Never>?
    var hasHeldStart: Bool { heldStart != nil }
    func finishHeldStart() { let waiter = heldStart; heldStart = nil; waiter?.resume() }
    var starts = 0
    var stops = 0
    var stopWasCancelled = false
    private var identity: [String: JSONValue] = [:]
    var currentIdentity: [String: JSONValue] { identity }
    let events: AsyncStream<[String: JSONValue]>
    private let continuation: AsyncStream<[String: JSONValue]>.Continuation
    init() { (events, continuation) = AsyncStream.makeStream() }
    private var receipt: [String: JSONValue] {
        ["providerClosed": .bool(true), "captureComplete": .bool(true),
         "openTurnCount": .number(0), "wireIncomplete": .bool(false)]
    }
    func emitPayload(_ payload: [String: JSONValue], identity: [String: JSONValue]? = nil) {
        continuation.yield((identity ?? self.identity).merging(["event": .string("live_event"), "payload": .object(payload)]) { _, new in new })
    }
    func emitClosed(complete: Bool, identity: [String: JSONValue]? = nil) {
        let evidence: [String: JSONValue] = complete ? receipt : [
            "providerClosed": .bool(false), "captureComplete": .bool(false), "openTurnCount": .number(0),
            "wireIncomplete": .bool(true), "sessionCloseSent": .bool(false), "reason": .string("owner_cancelled_or_failed")]
        continuation.yield((identity ?? self.identity).merging(["event": .string("live_closed"), "receipt": .object(evidence)]) { _, new in new })
    }
    func request(_ op: String, _ params: [String: JSONValue], timeout: UInt64) async throws -> [String: JSONValue] {
        switch op {
        case "capabilities": return ["voices": .array([.string("sol")])]
        case "auth_refresh":
            refreshes += 1
            if delayRefresh { try await Task.sleep(for: .seconds(30)) }
            return ["access_token": .string("fixture-only"), "refresh_token": .string("fixture-only"), "account_id": .string("fixture-only")]
        case "live_start":
            identity = ["session_id": params["session_id"]!, "epoch_id": params["epoch_id"]!]
            starts += 1
            if let startPayload { emitPayload(startPayload) }
            if terminalBeforeStartReply {
                emitClosed(complete: false)
                try await Task.sleep(for: .milliseconds(50))
            }
            if let startFailureCode { throw RuntimeFailure(code: startFailureCode) }
            if holdStart { await withCheckedContinuation { heldStart = $0 } }
            if delayStart { try await Task.sleep(for: .seconds(30)) }
            return ["sdp": .string("controlled-answer")]
        case "live_stop":
            stops += 1; stopWasCancelled = Task.isCancelled
            try Task.checkCancellation()
            guard starts > 0 else { throw RuntimeFailure(code: "NO_ACTIVE_SESSION") }
            if stopBehavior == .receiptThenFailure {
                continuation.yield(identity.merging(["event": .string("live_closed"), "receipt": .object(receipt)]) { _, new in new })
            } else if stopBehavior == .failureDuringDrain {
                continuation.yield(identity.merging(["event": .string("live_error")]) { _, new in new })
            }
            try await Task.sleep(for: .milliseconds(80))
            if stopBehavior == .receiptThenFailure { throw RuntimeFailure(code: "SESSION_CLOSED") }
            return receipt
        default: throw RuntimeFailure(code: "UNEXPECTED_FIXTURE_OPERATION")
        }
    }
}

private final class LifecycleMedia: MobileMedia, @unchecked Sendable {
    static var readyEvents: [[String: JSONValue]] { [
        ["type": .string("connection"), "detail": .string("connected")],
        ["type": .string("channel"), "detail": .string("open")],
        ["type": .string("data"), "event": .string("{\"type\":\"session.started\",\"session\":{\"id\":\"controlled-live-session\"}}")]
    ] }
    var lastInputRejectionDetails: String? { nil }
    var muted = true
    var emitOffer = true
    var creates = 0
    var answers = 0
    var inputStarts = 0
    var createEvents: [[String: JSONValue]] = []
    var answerEvents: [[String: JSONValue]]?
    private var created = false
    private var event: (@Sendable ([String: JSONValue]) -> Void)?
    private var callbacks: [@Sendable ([String: JSONValue]) -> Void] = []
    func emit(_ value: [String: JSONValue], generation: Int? = nil) {
        if let generation { callbacks[generation](value) } else { event?(value) }
    }
    func create(capacity: UInt32, maximumAge: Double, event: @escaping @Sendable ([String: JSONValue]) -> Void) async throws {
        self.event = event; creates += 1; created = true
        callbacks.append(event)
        for value in createEvents { event(value) }
        if emitOffer { event(["type": .string("offer"), "sdp": .string("fixture-offer")]) }
    }
    func command(_ values: [String: JSONValue]) async {
        if values["command"]?.string == "answer" {
            answers += 1
            for value in answerEvents ?? Self.readyEvents { event?(value) }
        }
        if values["command"]?.string == "start" { inputStarts += 1 }
    }
    @MainActor func setOutputGain(_ value: Double) async { muted = value == 0 }
    func append(_ samples: [Float], captureTimestampSeconds: Double?) -> Bool { true }
    func muteNow() { muted = true }
    func close() async { muted = true; event = nil; created = false }
    func drainedInput() async -> Bool { created }
}
@MainActor private final class LifecycleCapture: MobileCapture {
    var running = false
    var starts = 0
    func start(pcm: @escaping @Sendable (CapturedPCM) -> Void, onStopped: @escaping @Sendable (String) -> Void) async throws { running = true; starts += 1 }
    func stop() async throws { running = false }
}
@MainActor private final class LifecycleAudio: MobileAudioSession {
    var onInterrupted: (@Sendable (String) -> Void)?
    func activate(lector: Bool) throws {}
    func setDucking(_ enabled: Bool) throws {}
    func deactivate() throws {}
}
private final class LifecycleCredentials: MobileCredentials {
    var clears = 0
    var savedAt = Date()
    func load() throws -> ChatGPTCredentials? {
        ChatGPTCredentials(accessToken: "fixture-only", refreshToken: "fixture-only", idToken: nil, accountID: "fixture-only", savedAt: savedAt)
    }
    func save(_ credentials: ChatGPTCredentials) throws {}
    func clear() throws { clears += 1 }
}
