import XCTest
import AVFAudio
@testable import FielvioVox

/// Real AVAudioSession notifications, production coordinator and bundled resources.
/// The network/media endpoints are controlled; this is not a physical audio test.
@MainActor
final class AudioRouteIntegrationTests: XCTestCase {
    private func settle(_ condition: @escaping () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Session did not reach its expected state")
    }

    private func route(_ reason: AVAudioSession.RouteChangeReason) {
        NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
    }

    func testOutputDisconnectKeepsBothCaptionModesReceivingInput() async throws {
        for mode in [LiveMode.captions, .translatedCaptions] {
            let fixture = try RouteFixture(mode: mode)
            defer { fixture.cleanPreferences() }
            fixture.model.start()
            try await settle { fixture.model.statusKey == .listening }
            let stops = fixture.capture.stops
            route(.oldDeviceUnavailable)
            try await Task.sleep(for: .milliseconds(100))
            fixture.capture.deliver()
            XCTAssertTrue(fixture.model.active)
            XCTAssertNil(fixture.model.errorCode)
            XCTAssertEqual(fixture.model.statusKey, .listening)
            XCTAssertEqual(fixture.capture.stops, stops)
            XCTAssertEqual(fixture.media.receivedSamples, 240)
            fixture.model.stopSession(pause: false)
            try await settle { !fixture.model.active }
        }
    }

    func testNarratorDisconnectPausesThenManualResumeRejectsOldCallbacks() async throws {
        let fixture = try RouteFixture(mode: .lector)
        defer { fixture.cleanPreferences() }
        fixture.model.start()
        try await settle { fixture.model.statusKey == .listening }
        let oldCallback = fixture.audio.onInterrupted
        route(.oldDeviceUnavailable)
        try await settle { !fixture.model.active }
        XCTAssertTrue(fixture.model.paused)
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertEqual(fixture.model.statusKey.rawValue, "mobile.audioRoutePaused")
        XCTAssertTrue(fixture.media.muted)
        XCTAssertFalse(fixture.capture.running)
        fixture.model.applicationActivityChanged(true)
        XCTAssertFalse(fixture.model.active)
        fixture.model.start(resuming: true)
        try await settle { fixture.model.statusKey == .listening }
        oldCallback?("audio_route_disconnected")
        route(.newDeviceAvailable)
        route(.override)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(fixture.model.active)
        XCTAssertFalse(fixture.model.paused)
        fixture.model.stopSession(pause: false)
        // A queued notification must not undo explicit Stop or reopen playback.
        route(.oldDeviceUnavailable)
        try await settle { !fixture.model.active }
        XCTAssertFalse(fixture.model.paused)
        XCTAssertNil(fixture.model.errorCode)
        XCTAssertTrue(fixture.media.muted)
    }

    func testRealCaptureFailureStillEndsTheCaptionSession() async throws {
        let fixture = try RouteFixture(mode: .translatedCaptions)
        defer { fixture.cleanPreferences() }
        fixture.model.start()
        try await settle { fixture.model.statusKey == .listening }
        fixture.capture.failed?("capture_conversion_failed")
        try await settle { !fixture.model.active }
        XCTAssertEqual(fixture.model.errorCode, "capture_conversion_failed")
        XCTAssertFalse(fixture.model.paused)
        XCTAssertTrue(fixture.media.muted)
    }
}

@MainActor
private final class RouteFixture {
    let audio = AudioSessionController()
    let capture = RouteCapture()
    let media = RouteMedia()
    let model: MobileModel
    let suite = "cvx-route-integration-\(UUID().uuidString)"
    let defaults: UserDefaults
    init(mode: LiveMode) throws {
        defaults = UserDefaults(suiteName: suite)!
        let store = MobilePreferenceStore(defaults: defaults)
        var preferences = MobilePreferences(); preferences.mode = mode
        preferences.audioConsentVersion = MobilePreferences.currentAudioConsentVersion
        store.save(preferences)
        var services = MobileServices(runtime: RouteRuntime(), media: media, capture: capture,
            audioSession: audio, credentials: RouteCredentials(), runtimeAvailable: true,
            mediaAvailable: true, captureSupported: { true }, resources: {
                (try MobileResources.read("languages", as: LanguageRegistry.self),
                 try MobileResources.read("prompts", as: PromptCatalog.self))
            })
        services.automaticUsageUpdates = false
        model = MobileModel(services: services, preferenceStore: store)
    }
    func cleanPreferences() { defaults.removePersistentDomain(forName: suite) }
}

private final class RouteRuntime: MobileRuntime, @unchecked Sendable {
    let events: AsyncStream<[String: JSONValue]>
    private let continuation: AsyncStream<[String: JSONValue]>.Continuation
    init() { (events, continuation) = AsyncStream.makeStream() }
    func request(_ op: String, _ params: [String: JSONValue], timeout: UInt64) async throws -> [String: JSONValue] {
        switch op {
        case "capabilities": return ["voices": .array([.string("sol")])]
        case "live_start": return ["sdp": .string("controlled-answer")]
        case "live_stop": return ["providerClosed": .bool(true), "captureComplete": .bool(true),
                                 "openTurnCount": .number(0), "wireIncomplete": .bool(false)]
        default: throw RuntimeFailure(code: "UNEXPECTED_TEST_REQUEST")
        }
    }
}

private final class RouteMedia: MobileMedia, @unchecked Sendable {
    var lastInputRejectionDetails: String? { nil }
    private var event: (@Sendable ([String: JSONValue]) -> Void)?
    var receivedSamples = 0
    var muted = true
    func create(capacity: UInt32, maximumAge: Double, event: @escaping @Sendable ([String: JSONValue]) -> Void) async throws {
        self.event = event
        event(["type": .string("offer"), "sdp": .string("controlled-offer")])
    }
    func command(_ values: [String: JSONValue]) async {
        if values["command"]?.string == "answer" {
            event?(["type": .string("connection"), "detail": .string("connected")])
            event?(["type": .string("channel"), "detail": .string("open")])
            event?(["type": .string("data"), "event": .string("{\"type\":\"session.started\",\"session\":{\"id\":\"controlled-live-session\"}}")])
        }
    }
    @MainActor func setOutputGain(_ value: Double) async { muted = value == 0 }
    func append(_ samples: [Float], captureTimestampSeconds: Double?) -> Bool { receivedSamples += samples.count; return true }
    func muteNow() { muted = true }
    func close() async { event = nil }
    func drainedInput() async -> Bool { true }
}

@MainActor
private final class RouteCapture: MobileCapture {
    var running = false
    var stops = 0
    var failed: (@Sendable (String) -> Void)?
    private var pcm: (@Sendable (CapturedPCM) -> Void)?
    func start(pcm: @escaping @Sendable (CapturedPCM) -> Void, onStopped: @escaping @Sendable (String) -> Void) async throws {
        self.pcm = pcm; failed = onStopped; running = true
    }
    func stop() async throws { running = false; pcm = nil; stops += 1 }
    func deliver() { pcm?(CapturedPCM(samples: Array(repeating: 0.05, count: 240), sampleRate: 24_000, timestampSeconds: 1)) }
}

private struct RouteCredentials: MobileCredentials {
    func load() throws -> ChatGPTCredentials? {
        ChatGPTCredentials(accessToken: "fixture-only", refreshToken: "fixture-only", idToken: nil, accountID: "fixture-only", savedAt: Date())
    }
    func save(_ credentials: ChatGPTCredentials) throws {}
    func clear() throws {}
}
