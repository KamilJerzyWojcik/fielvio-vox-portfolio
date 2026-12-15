import XCTest
import Combine
@testable import FielvioVox

/// Production facade and bundled resources with real isolated preferences/usage storage.
/// Network, browser, capture and credential ports are controlled; no real account is used.
@MainActor
final class MobileCompositionIntegrationTests: XCTestCase {
    func testFirstStartDoesNotOpenCaptureOrProviderBeforeAudioSharingConsent() async throws {
        let fixture = CompositionFixture(audioConsent: false)
        defer { fixture.clean() }
        fixture.model.start()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(fixture.model.active)
        XCTAssertEqual(fixture.capture.starts, 0)
        let providerStarts = await fixture.runtime.count("live_start")
        XCTAssertEqual(providerStarts, 0)
        XCTAssertTrue(fixture.model.audioConsentRequested)
        fixture.model.respondToAudioConsent(allow: false)
        XCTAssertFalse(fixture.model.audioConsentRequested)
        XCTAssertEqual(fixture.preferences.load().audioConsentVersion, 0)
        fixture.model.respondToAudioConsent(allow: true)
        XCTAssertEqual(fixture.capture.starts, 0, "A late consent callback must not start a cancelled request")
    }

    func testAudioConsentPersistsAndLogoutClearsItBeforeAnotherAccountStarts() async throws {
        let fixture = CompositionFixture(audioConsent: false)
        defer { fixture.clean() }
        fixture.model.start()
        fixture.model.respondToAudioConsent(allow: true)
        try await fixture.wait { fixture.model.statusKey == .listening }
        XCTAssertEqual(fixture.preferences.load().audioConsentVersion, MobilePreferences.currentAudioConsentVersion)
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        let restored = CompositionFixture(suite: fixture.suite, audioConsent: false)
        defer { restored.clean() }
        restored.model.start()
        try await restored.wait { restored.model.statusKey == .listening }
        XCTAssertFalse(restored.model.audioConsentRequested)
        restored.model.signOut()
        try await restored.wait { !restored.model.signedIn && !restored.model.signOutBusy }
        XCTAssertEqual(restored.preferences.load().audioConsentVersion, 0)
        restored.model.respondToAudioConsent(allow: true)
        XCTAssertFalse(restored.model.active)
    }

    func testStopCancelsPendingConsentWithoutStartingMedia() async throws {
        let fixture = CompositionFixture(audioConsent: false)
        defer { fixture.clean() }
        fixture.model.start()
        fixture.model.stopSession(pause: false)
        fixture.model.respondToAudioConsent(allow: true)
        XCTAssertFalse(fixture.model.audioConsentRequested)
        XCTAssertEqual(fixture.capture.starts, 0)
        XCTAssertEqual(fixture.preferences.load().audioConsentVersion, 0)
    }

    func testFullFacadeNeverTouchesLiteStorageDuringStartStopOrForegroundRefresh() async throws {
        let fixture = CompositionFixture(usageWriteFails: true)
        defer { fixture.clean() }
        fixture.usage.failLoad = true
        XCTAssertTrue(fixture.model.canStart)
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.clock.advance(45)
        fixture.model.refreshUsage()
        fixture.model.applicationActivityChanged(true)
        fixture.model.stopSession(pause: false)
        try await fixture.wait { !fixture.model.active }
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.model.statusKey, .completed)
        XCTAssertFalse(fixture.model.isLite)
        XCTAssertEqual(fixture.usage.loads, 0)
        XCTAssertEqual(fixture.usage.saves, 0)
    }

    func testMigratedPreferencesSurviveReconstructionAndSessionLocksPreserveChoices() async throws {
        var original = MobilePreferences()
        original.mode = .lector; original.source = "de"; original.target = "sv"
        original.voice = "cove"; original.captionFontSize = 32
        original.captionBackgroundOpacity = 0.6; original.lectorVolume = 0.35
        let first = CompositionFixture(preferences: original)
        defer { first.clean() }
        var migrated = original; migrated.target = "en"
        migrated.audioConsentVersion = MobilePreferences.currentAudioConsentVersion
        XCTAssertEqual(first.preferences.load(), migrated)
        let restored = CompositionFixture(suite: first.suite)
        defer { restored.clean() }
        try await restored.wait { restored.model.voiceNames.contains("cove") }
        XCTAssertEqual(restored.model.source, original.source)
        XCTAssertEqual(restored.model.target, "en")
        XCTAssertEqual(restored.model.voice, original.voice)
        XCTAssertEqual(restored.model.captionFontSize, original.captionFontSize)
        XCTAssertEqual(restored.model.captionBackgroundOpacity, original.captionBackgroundOpacity)
        XCTAssertEqual(restored.model.lectorVolume, original.lectorVolume)
        restored.model.start()
        try await restored.wait { restored.model.statusKey == .listening }
        assertSelectionIsLocked(restored, expected: migrated)
        restored.model.setCaptionFontSize(34)
        restored.model.setLectorVolume(0.2)
        XCTAssertEqual(restored.model.captionFontSize, 34)
        XCTAssertEqual(restored.model.lectorVolume, 0.2)
        restored.model.stopSession(pause: true)
        try await restored.wait { restored.model.paused && !restored.model.active }
        assertSelectionIsLocked(restored, expected: migrated)
        XCTAssertEqual(restored.preferences.load().captionFontSize, 34)
        XCTAssertEqual(restored.preferences.load().lectorVolume, 0.2)
        restored.model.stopSession(pause: false)
        XCTAssertFalse(restored.model.selectionLocked)
        restored.model.selectSource("fr")
        XCTAssertEqual(restored.model.source, "fr")
        XCTAssertEqual(restored.preferences.load().source, "fr")
    }

    func testLiteFacadeBillsAfterCaptureConsentAndSettlesBeforeDelayedTeardown() async throws {
        let fixture = CompositionFixture(edition: .lite)
        defer { fixture.clean() }
        fixture.capture.holdStart = true
        fixture.capture.holdStop = true
        fixture.model.start()
        try await fixture.wait { fixture.capture.startPending }
        fixture.clock.advance(40)
        fixture.model.refreshUsage()
        XCTAssertEqual(fixture.model.remainingDailySeconds, 300)
        XCTAssertEqual(try fixture.usage.persisted.load()?.usedSeconds, 0)
        fixture.capture.completeStart()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.clock.advance(12.5)
        fixture.model.stopSession(pause: false)
        XCTAssertTrue(fixture.media.muted)
        XCTAssertEqual(fixture.model.remainingDailySeconds, 288)
        XCTAssertEqual(try fixture.usage.persisted.load()?.usedSeconds, 12.5)
        try await fixture.wait { fixture.capture.stopPending }
        fixture.clock.advance(100)
        fixture.model.refreshUsage()
        XCTAssertEqual(fixture.model.remainingDailySeconds, 288)
        XCTAssertEqual(try fixture.usage.persisted.load()?.usedSeconds, 12.5)
        fixture.capture.completeStop()
        try await fixture.wait { !fixture.model.active }
        let restored = CompositionFixture(edition: .lite, suite: fixture.suite)
        defer { restored.clean() }
        XCTAssertEqual(restored.model.remainingDailySeconds, 288)
        XCTAssertTrue(restored.model.canStart)
        XCTAssertFalse(restored.model.active)
    }

    func testUsageWriteFailureAtInitializationOrDayRefreshPreventsCaptureAndProviderStart() async throws {
        for failAtInitialization in [true, false] {
            let fixture = CompositionFixture(edition: .lite, usageWriteFails: failAtInitialization)
            defer { fixture.clean() }
            if !failAtInitialization {
                fixture.usage.failSave = true
                fixture.clock.advance(86_400)
            }
            fixture.model.start()
            XCTAssertFalse(fixture.model.canStart)
            XCTAssertFalse(fixture.model.active)
            XCTAssertEqual(fixture.model.remainingDailySeconds, 0)
            XCTAssertEqual(fixture.model.errorCode, "LITE_USAGE_UNAVAILABLE")
            XCTAssertEqual(fixture.capture.starts, 0)
            let starts = await fixture.runtime.count("live_start")
            XCTAssertEqual(starts, 0)
        }
    }

    func testAuthenticationCompletionPublishesTheFacadeOnlyAfterCredentialSave() async throws {
        let fixture = CompositionFixture(signedIn: false)
        defer { fixture.clean() }
        var observedPersistedSignIn = false
        let observation = fixture.model.objectWillChange.sink {
            Task { @MainActor in
                guard fixture.model.signedIn else { return }
                XCTAssertEqual(fixture.credentials.saved?.accountID, "synthetic-account")
                observedPersistedSignIn = true
            }
        }
        defer { observation.cancel() }
        fixture.model.signIn()
        try await fixture.wait { fixture.model.deviceCode == "SYNTHETIC-CODE" && !fixture.model.loginBusy }
        fixture.model.completeLogin()
        try await fixture.wait { await fixture.runtime.count("device_code_complete") == 1 }
        XCTAssertFalse(fixture.model.signedIn)
        XCTAssertNil(fixture.credentials.saved)
        XCTAssertEqual(fixture.model.statusKey, .confirmingLogin)
        await fixture.runtime.completeAuthentication()
        try await fixture.wait { fixture.model.signedIn && !fixture.model.loginBusy && observedPersistedSignIn }
        XCTAssertTrue(observedPersistedSignIn)
        XCTAssertTrue(fixture.model.canStart)
        XCTAssertNil(fixture.model.deviceCode)
        XCTAssertEqual(fixture.model.statusKey, .ready)
        XCTAssertEqual(fixture.capture.starts, 0)
        XCTAssertEqual(fixture.browser.openedURL?.host, "auth.openai.com")
    }

    func testFailedCredentialClearRetainsLoginAndRetryLogsOutAfterCleanup() async throws {
        let fixture = CompositionFixture()
        defer { fixture.clean() }
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.media.transcript("A persisted account remains signed in until deletion succeeds.")
        try await fixture.wait { !fixture.model.original.isEmpty }
        fixture.capture.holdStop = true
        fixture.credentials.failClear = true
        fixture.credentials.beforeClear = {
            XCTAssertFalse(fixture.capture.running)
            XCTAssertTrue(fixture.media.muted)
        }
        fixture.model.signOut()
        try await fixture.wait { fixture.capture.stopPending }
        XCTAssertTrue(fixture.model.signedIn)
        XCTAssertTrue(fixture.model.signOutBusy)
        XCTAssertEqual(fixture.credentials.clears, 0)
        fixture.capture.completeStop()
        try await fixture.wait { !fixture.model.signOutBusy }
        XCTAssertTrue(fixture.model.signedIn)
        XCTAssertNotNil(fixture.credentials.saved)
        XCTAssertEqual(fixture.model.errorCode, "KEYCHAIN_DELETE_FAILED_TEST")
        fixture.credentials.failClear = false
        fixture.model.signOut()
        try await fixture.wait { !fixture.model.signOutBusy && !fixture.model.signedIn }
        XCTAssertNil(fixture.credentials.saved)
        XCTAssertEqual(fixture.credentials.clears, 2)
        XCTAssertEqual(fixture.model.statusKey, .signedOut)
        XCTAssertEqual(fixture.model.original, "")
        XCTAssertEqual(fixture.model.translated, "")
        XCTAssertFalse(fixture.model.active)
        XCTAssertFalse(fixture.model.paused)
    }

    func testLogoutRetainsCredentialsUntilLocalAudioDeactivationRetrySucceeds() async throws {
        let fixture = CompositionFixture()
        defer { fixture.clean() }
        fixture.model.start()
        try await fixture.wait { fixture.model.statusKey == .listening }
        fixture.audio.failNextDeactivation = true

        fixture.model.signOut()
        try await fixture.wait { !fixture.model.signOutBusy }
        XCTAssertTrue(fixture.model.signedIn)
        XCTAssertNotNil(fixture.credentials.saved)
        XCTAssertEqual(fixture.credentials.clears, 0)
        XCTAssertEqual(fixture.model.errorCode, "AUDIO_PRIORITY_FAILED")
        XCTAssertEqual(fixture.audio.deactivations, 1)
        XCTAssertFalse(fixture.capture.running)
        XCTAssertTrue(fixture.media.muted)

        fixture.model.signOut()
        try await fixture.wait { !fixture.model.signOutBusy && !fixture.model.signedIn }
        XCTAssertNil(fixture.credentials.saved)
        XCTAssertEqual(fixture.credentials.clears, 1)
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.model.statusKey, .signedOut)
        XCTAssertEqual(fixture.audio.deactivations, 2)
        XCTAssertEqual(fixture.capture.stops, 1)
        XCTAssertEqual(fixture.media.closes, 1)
        let providerStops = await fixture.runtime.count("live_stop")
        XCTAssertEqual(providerStops, 1)
    }

    private func assertSelectionIsLocked(_ fixture: CompositionFixture, expected: MobilePreferences) {
        XCTAssertTrue(fixture.model.selectionLocked)
        fixture.model.selectMode(.captions)
        fixture.model.selectSource("fr")
        fixture.model.selectTarget("it")
        fixture.model.swapLanguages()
        fixture.model.selectVoice("sol")
        XCTAssertEqual(fixture.model.mode, expected.mode)
        XCTAssertEqual(fixture.model.source, expected.source)
        XCTAssertEqual(fixture.model.target, expected.target)
        XCTAssertEqual(fixture.model.voice, expected.voice)
        XCTAssertEqual(fixture.preferences.load().source, expected.source)
    }
}

@MainActor
private final class CompositionFixture {
    let suite: String
    let defaults: UserDefaults
    let preferences: MobilePreferenceStore
    let usage: CompositionUsageStore
    let runtime = CompositionRuntime()
    let media = CompositionMedia()
    let capture = CompositionCapture()
    let audio = CompositionAudio()
    let browser = CompositionBrowser()
    let credentials: CompositionCredentials
    let clock = CompositionClock()
    var model: MobileModel!

    init(edition: MobileReleaseConfiguration.Edition = .full, signedIn: Bool = true,
         usageWriteFails: Bool = false, preferences initial: MobilePreferences? = nil, suite: String? = nil,
         audioConsent: Bool = true) {
        self.suite = suite ?? "cvx-composition-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: self.suite)!
        preferences = MobilePreferenceStore(defaults: defaults)
        if let initial { preferences.save(initial) }
        if audioConsent {
            var allowed = preferences.load()
            allowed.audioConsentVersion = MobilePreferences.currentAudioConsentVersion
            preferences.save(allowed)
        }
        usage = CompositionUsageStore(defaults: defaults)
        usage.failSave = usageWriteFails
        credentials = CompositionCredentials(signedIn: signedIn)
        var services = MobileServices(runtime: runtime, media: media, capture: capture,
            audioSession: audio, credentials: credentials, runtimeAvailable: true,
            mediaAvailable: true, captureSupported: { true }, resources: {
                (try MobileResources.read("languages", as: LanguageRegistry.self),
                 try MobileResources.read("prompts", as: PromptCatalog.self))
            })
        services.authBrowser = browser
        services.releaseConfiguration = { MobileReleaseConfiguration(edition: edition) }
        services.usageStore = usage
        services.usageNow = { [clock] in clock.sample() }
        services.usageCalendar = {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            return calendar
        }
        services.automaticUsageUpdates = false
        model = MobileModel(services: services, preferenceStore: preferences)
    }

    func clean() {
        capture.completeStart(); capture.completeStop()
        defaults.removePersistentDomain(forName: suite)
    }
    func wait(file: StaticString = #filePath, line: UInt = #line, _ condition: @escaping () async -> Bool) async throws {
        for _ in 0..<300 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("Composed model did not settle: \(model.statusKey.rawValue), \(model.errorCode ?? "no error")", file: file, line: line)
        throw RuntimeFailure(code: "COMPOSITION_TEST_TIMEOUT")
    }
}

private actor CompositionRuntime: MobileRuntime {
    nonisolated let events = AsyncStream<[String: JSONValue]> { _ in }
    private var calls: [String] = []
    private var authCompletion: CheckedContinuation<[String: JSONValue], Never>?
    func count(_ operation: String) -> Int { calls.filter { $0 == operation }.count }
    func request(_ op: String, _ params: [String: JSONValue], timeout: UInt64) async throws -> [String: JSONValue] {
        calls.append(op)
        switch op {
        case "capabilities": return ["voices": .array([.string("sol"), .string("cove")])]
        case "live_start": return ["sdp": .string("synthetic-answer")]
        case "live_stop": return ["providerClosed": .bool(true), "captureComplete": .bool(true),
                                  "openTurnCount": .number(0), "wireIncomplete": .bool(false)]
        case "device_code_request": return ["user_code": .string("SYNTHETIC-CODE"),
                                            "verification_url": .string("https://auth.openai.com/device")]
        case "device_code_complete": return await withCheckedContinuation { authCompletion = $0 }
        default: throw RuntimeFailure(code: "UNEXPECTED_COMPOSITION_OPERATION")
        }
    }
    func completeAuthentication() {
        authCompletion?.resume(returning: ["access_token": .string("synthetic-access"),
            "refresh_token": .string("synthetic-refresh"), "account_id": .string("synthetic-account")])
        authCompletion = nil
    }
}

private final class CompositionMedia: MobileMedia, @unchecked Sendable {
    var lastInputRejectionDetails: String? { nil }
    var muted = true
    var closes = 0
    private var event: (@Sendable ([String: JSONValue]) -> Void)?
    func create(capacity: UInt32, maximumAge: Double, event: @escaping @Sendable ([String: JSONValue]) -> Void) async throws {
        self.event = event; event(["type": .string("offer"), "sdp": .string("synthetic-offer")])
    }
    func command(_ values: [String: JSONValue]) async {
        guard values["command"]?.string == "answer" else { return }
        event?(["type": .string("connection"), "detail": .string("connected")])
        event?(["type": .string("channel"), "detail": .string("open")])
        event?(["type": .string("data"), "event": .string("{\"type\":\"session.started\",\"session\":{\"id\":\"controlled-live-session\"}}")])
    }
    func transcript(_ text: String) {
        // SourceLedger requires the first sequenced transcript event to start at zero.
        let payload: [String: JSONValue] = ["type": .string("input_transcript.added"),
            "item": .object(["id": .string("synthetic-source"), "text": .string(text)]), "seq": .number(0)]
        let encoded = try! JSONEncoder().encode(payload)
        event?(["type": .string("data"), "event": .string(String(decoding: encoded, as: UTF8.self))])
    }
    @MainActor func setOutputGain(_ value: Double) async { muted = value == 0 }
    func append(_ samples: [Float], captureTimestampSeconds: Double?) -> Bool { true }
    func muteNow() { muted = true }
    func close() async { closes += 1; muted = true; event = nil }
    func drainedInput() async -> Bool { true }
}

@MainActor
private final class CompositionCapture: MobileCapture {
    var holdStart = false
    var holdStop = false
    var starts = 0
    var stops = 0
    var running = false
    private var startContinuation: CheckedContinuation<Void, Never>?
    private var stopContinuation: CheckedContinuation<Void, Never>?
    var startPending: Bool { startContinuation != nil }
    var stopPending: Bool { stopContinuation != nil }
    func start(pcm: @escaping @Sendable (CapturedPCM) -> Void, onStopped: @escaping @Sendable (String) -> Void) async throws {
        starts += 1
        if holdStart { await withCheckedContinuation { startContinuation = $0 } }
        running = true
    }
    func stop() async throws {
        stops += 1
        if holdStop { await withCheckedContinuation { stopContinuation = $0 } }
        running = false
    }
    func completeStart() { holdStart = false; startContinuation?.resume(); startContinuation = nil }
    func completeStop() { holdStop = false; stopContinuation?.resume(); stopContinuation = nil }
}

@MainActor
private final class CompositionAudio: MobileAudioSession {
    var onInterrupted: (@Sendable (String) -> Void)?
    var failNextDeactivation = false
    var deactivations = 0
    func activate(lector: Bool) throws {}
    func setDucking(_ enabled: Bool) throws {}
    func deactivate() throws {
        deactivations += 1
        if failNextDeactivation {
            failNextDeactivation = false
            throw RuntimeFailure(code: "CONTROLLED_DEACTIVATION_FAILURE")
        }
    }
}

@MainActor
private final class CompositionBrowser: MobileAuthBrowser {
    var openedURL: URL?
    func open(_ url: URL, completion: @escaping @MainActor (MobileAuthBrowserOutcome) -> Void) -> Bool {
        openedURL = url; return true
    }
    func close() {}
}

private final class CompositionCredentials: MobileCredentials {
    var saved: ChatGPTCredentials?
    var failClear = false
    var clears = 0
    var beforeClear: (() -> Void)?
    init(signedIn: Bool) {
        if signedIn {
            saved = ChatGPTCredentials(accessToken: "synthetic-access", refreshToken: "synthetic-refresh",
                                      idToken: nil, accountID: "synthetic-account", savedAt: Date())
        }
    }
    func load() throws -> ChatGPTCredentials? { saved }
    func save(_ credentials: ChatGPTCredentials) throws { saved = credentials }
    func clear() throws {
        beforeClear?(); clears += 1
        if failClear { throw RuntimeFailure(code: "KEYCHAIN_DELETE_FAILED_TEST") }
        saved = nil
    }
}

private final class CompositionUsageStore: MobileUsageStore {
    let persisted: DailyUsageStore
    var loads = 0
    var saves = 0
    var failLoad = false
    var failSave = false
    init(defaults: UserDefaults) { persisted = DailyUsageStore(defaults: defaults) }
    func load() throws -> DailyUsageState? {
        loads += 1
        if failLoad { throw RuntimeFailure(code: "CONTROLLED_USAGE_READ_FAILURE") }
        return try persisted.load()
    }
    func save(_ state: DailyUsageState) throws {
        saves += 1
        if failSave { throw RuntimeFailure(code: "CONTROLLED_USAGE_WRITE_FAILURE") }
        try persisted.save(state)
    }
}

private final class CompositionClock: @unchecked Sendable {
    private let lock = NSLock()
    private var instant = UsageInstant(date: Date(timeIntervalSince1970: 1_700_010_000), uptime: 1_000)
    func sample() -> UsageInstant { lock.withLock { instant } }
    func advance(_ seconds: TimeInterval) {
        lock.withLock { instant = UsageInstant(date: instant.date.addingTimeInterval(seconds), uptime: instant.uptime + seconds) }
    }
}
