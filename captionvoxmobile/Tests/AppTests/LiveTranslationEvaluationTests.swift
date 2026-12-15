import XCTest
import AVFoundation
@testable import FielvioVox

/// Opt-in real-provider evaluation. Never runs from ordinary regression.
/// Credentials stay in the simulator's Keychain; only synthetic input/output is attached.
@MainActor
final class LiveTranslationEvaluationTests: XCTestCase {
    struct Trial: Decodable {
        let id: String
        let source: String
        let target: String
        let mode: String
        let fixture: String
        var catalog: String?
    }
    struct Run: Decodable { let id: String; let trials: [Trial] }

    func testExplicitlyRequestedRealProviderMatrix() async throws {
        guard ProcessInfo.processInfo.environment["CVX_REAL_EVALUATION"] == "1" else {
            throw XCTSkip("Real provider evaluation requires an explicit opt-in test run.")
        }
        #if !targetEnvironment(simulator)
        throw XCTSkip("This evaluation is restricted to the simulator.")
        #else
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CaptionVoxEvaluation", isDirectory: true)
        let run = try JSONDecoder().decode(Run.self, from: Data(contentsOf: folder.appendingPathComponent("run.json")))
        XCTAssertFalse(run.trials.isEmpty)
        var results: [[String: Any]] = []
        for trial in run.trials {
            let result = await evaluate(trial, folder: folder)
            results.append(result)
            let data = try JSONSerialization.data(withJSONObject: ["run": run.id, "results": results], options: [.prettyPrinted, .sortedKeys])
            try data.write(to: folder.appendingPathComponent("results.json"), options: .atomic)
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
            attachment.name = "Live-evaluation-\(trial.id)"; attachment.lifetime = .keepAlways; add(attachment)
            guard result["status"] as? String == "TECHNICALLY_COMPLETE" else {
                XCTFail("Real-provider evaluation stopped: \(result["error"] as? String ?? "INCOMPLETE"). See synthetic-result attachment.")
                break
            }
        }
        #endif
    }

    private func evaluate(_ trial: Trial, folder: URL) async -> [String: Any] {
        let started = ProcessInfo.processInfo.systemUptime
        let capture = EvaluationCapture()
        let runtime = RuntimeClient()
        let media = NativeMedia()
        let audio = AudioSessionController()
        var result: [String: Any] = ["id": trial.id, "source": trial.source, "target": trial.target,
            "mode": trial.mode, "status": "TECHNICAL_FAILURE", "capture": "synthetic_24k_PCM",
            "audiblePlayback": false, "startedUTC": ISO8601DateFormatter().string(from: Date())]
        #if targetEnvironment(simulator)
        result["platform"] = "iOS_simulator"
        #else
        result["platform"] = "physical_iPhone"
        #endif
        let suite = "CaptionVoxEvaluation." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var model: MobileModel?
        do {
            guard RuntimeClient.isAvailable, NativeMedia.isAvailable else { throw RuntimeFailure(code: "NATIVE_UNAVAILABLE") }
            guard try CredentialStore().load() != nil else { throw RuntimeFailure(code: "IPHONE_LOGIN_REQUIRED") }
            let file = folder.appendingPathComponent(trial.fixture)
            let input = try AVAudioFile(forReading: file)
            guard input.processingFormat.sampleRate == 24_000, input.processingFormat.channelCount == 1,
                  let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: AVAudioFrameCount(input.length)) else {
                throw RuntimeFailure(code: "INVALID_EVALUATION_AUDIO")
            }
            try input.read(into: buffer)
            guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { throw RuntimeFailure(code: "EMPTY_EVALUATION_AUDIO") }
            capture.samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            result["fixtureSamples"] = capture.samples.count
            var services = MobileServices(runtime: runtime, media: media, capture: capture, audioSession: audio,
                credentials: CredentialStore(), runtimeAvailable: true, mediaAvailable: true, captureSupported: { true }, resources: {
                    let registry = try MobileResources.read("languages", as: LanguageRegistry.self)
                    let catalog: PromptCatalog
                    if let name = trial.catalog {
                        catalog = try JSONDecoder().decode(PromptCatalog.self, from: Data(contentsOf: folder.appendingPathComponent(name)))
                    } else { catalog = try MobileResources.read("prompts", as: PromptCatalog.self) }
                    return (registry, catalog)
                })
            services.automaticUsageUpdates = false
            services.releaseConfiguration = { MobileReleaseConfiguration(edition: .full) }
            let session = MobileModel(services: services, preferenceStore: MobilePreferenceStore(defaults: defaults))
            model = session
            guard let mode = LiveMode(rawValue: trial.mode), mode != .captions else { throw RuntimeFailure(code: "INVALID_EVALUATION_MODE") }
            session.selectMode(mode)
            session.selectSource(trial.source); session.selectTarget(trial.target); session.setLectorVolume(0)
            guard session.source == trial.source, session.target == trial.target, session.canStart else {
                throw RuntimeFailure(code: session.errorCode ?? "PAIR_NOT_AVAILABLE")
            }
            session.start()
            session.respondToAudioConsent(allow: true)
            var firstText: Double?
            while ProcessInfo.processInfo.systemUptime - started < 75 {
                if !session.translated.isEmpty && firstText == nil { firstText = ProcessInfo.processInfo.systemUptime - started }
                if session.errorCode != nil || capture.done { break }
                try await Task.sleep(for: .milliseconds(25))
            }
            if capture.done { try await Task.sleep(for: .seconds(2)) }
            session.stopSession(pause: false)
            let stopping = ProcessInfo.processInfo.systemUptime
            while session.active && ProcessInfo.processInfo.systemUptime - stopping < 40 {
                try await Task.sleep(for: .milliseconds(25))
            }
            result["original"] = session.original
            result["translated"] = session.translated
            result["submittedSamples"] = capture.emittedSamples
            result["captureFinished"] = capture.done
            result["maximumPacingLagSeconds"] = capture.maximumLag
            result["sessionClosed"] = !session.active
            result["statusKey"] = session.statusKey.rawValue
            if let firstText { result["firstTextFromStartSeconds"] = firstText }
            if let inputStart = capture.startedAt { result["inputStartedFromStartSeconds"] = inputStart - started }
            if let error = session.errorCode { result["error"] = error }
            else if !capture.done || session.active || session.translated.isEmpty { result["error"] = "INCOMPLETE_EVALUATION" }
            else { result["status"] = "TECHNICALLY_COMPLETE" }
        } catch {
            result["error"] = (error as? RuntimeFailure)?.code ?? "EVALUATION_FAILED"
        }
        // Always mute and stop before returning, including setup/cancellation errors.
        model?.stopSession(pause: false)
        let cleanup = ProcessInfo.processInfo.systemUptime
        while model?.active == true && ProcessInfo.processInfo.systemUptime - cleanup < 40 {
            try? await Task.sleep(for: .milliseconds(25))
        }
        media.muteNow(); try? await capture.stop(); await media.close(); try? audio.deactivate()
        await runtime.shutdown()
        result["seconds"] = ProcessInfo.processInfo.systemUptime - started
        return result
    }
}

@MainActor
private final class EvaluationCapture: MobileCapture {
    var samples: [Float] = []
    private(set) var done = false
    private(set) var emittedSamples = 0
    private(set) var maximumLag = 0.0
    private(set) var startedAt: Double?
    private var feeder: Task<Void, Never>?
    func start(pcm: @escaping @Sendable (CapturedPCM) -> Void, onStopped: @escaping @Sendable (String) -> Void) async throws {
        var input = samples
        input += [Float](repeating: 0, count: (480 - input.count % 480) % 480 + 4 * 24_000)
        let fixed = input
        let start = ProcessInfo.processInfo.systemUptime; startedAt = start
        feeder = Task.detached { [weak self] in
            var deadline = start
            var maximumLag = 0.0
            for offset in stride(from: 0, to: fixed.count, by: 480) {
                if Task.isCancelled { return }
                let remaining = deadline - ProcessInfo.processInfo.systemUptime
                if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
                if Task.isCancelled { return }
                let now = ProcessInfo.processInfo.systemUptime
                maximumLag = max(maximumLag, now - deadline)
                if now - deadline > 0.08 { deadline = now }
                pcm(CapturedPCM(samples: Array(fixed[offset..<offset + 480]), sampleRate: 24_000,
                                timestampSeconds: start + Double(offset) / 24_000))
                deadline += 0.02
                await MainActor.run { self?.emittedSamples = offset + 480 }
            }
            await MainActor.run { self?.maximumLag = maximumLag; self?.done = true }
        }
    }
    func stop() async throws { feeder?.cancel(); await feeder?.value; feeder = nil }
}
