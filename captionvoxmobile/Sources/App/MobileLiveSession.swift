import Foundation
import OSLog

/// Owns one live session and its native/runtime lifecycle. Authentication and
/// persisted choices enter only through an injected credential provider and snapshot.
@MainActor
final class MobileLiveSession {
    var onChange: (() -> Void)?
    private(set) var statusKey: MobileStringKey = .ready { didSet { changed() } }
    private(set) var errorCode: String? { didSet { changed() } }
    private(set) var technicalDetails = "" { didSet { changed() } }
    private(set) var busy = false { didSet { changed() } }
    private(set) var paused = false { didSet { changed() } }
    private(set) var original = "" { didSet { changed() } }
    private(set) var translated = "" { didSet { changed() } }
    private var gate = SessionGate() { didSet { changed() } }
    private var signingOut = false
    private let runtime: any MobileRuntime
    private let media: any MobileMedia
    private let capture: any MobileCapture
    private let audioSession: any MobileAudioSession
    private let catalog: PromptCatalog
    private let languageCodes: Set<String>
    private let freshCredentials: () async throws -> ChatGPTCredentials
    private let usage: MobileUsageAccounting
    private let isLite: Bool
    private let usageDeadline: UsageDeadlineGate
    private var usageBlockedEpoch: String?
    private var usageTicker: Task<Void, Never>?
    private var eventTask: Task<Void, Never>?
    private var startTask: Task<Void, Never>?
    private var startEvidence = LiveStartEvidence()
    private let sessionClosure = MobileSessionClosure()
    private var captureCleanupPending: Bool {
        get { sessionClosure.current?.captureCleanupPending ?? false }
        set { sessionClosure.current?.captureCleanupPending = newValue }
    }
    private var providerReceipt: [String: JSONValue]? {
        get { sessionClosure.current?.providerReceipt }
        set { sessionClosure.current?.providerReceipt = newValue }
    }
    private var inputDrained: Bool {
        get { sessionClosure.current?.inputDrained ?? false }
        set { sessionClosure.current?.inputDrained = newValue }
    }
    private var sourceLedger = SourceLedger()
    private var translationLedger = TranslationLedger()
    private var offer: String?
    private var readiness = LiveReadiness()
    var startupDiagnosticSnapshot: [String: JSONValue] {
        startEvidence.diagnosticSnapshot(receipt: providerReceipt,
            inputDrained: sessionClosure.current?.inputDrainAttempted == true ? inputDrained : nil,
            rtcConnected: readiness.rtcConnected, channelOpen: readiness.channelOpen,
            providerStarted: readiness.providerStarted).merging(readiness.diagnosticSnapshot) { _, readiness in readiness }
    }
    private var pauseAfterClose = false
    private var pauseStatusKey: MobileStringKey = .paused
    private var originalPrefix = ""
    private var translatedPrefix = ""
    private var outputActivity = false
    private var outputActivitySequence = -1
    private var outputReady = false
    private var outputEnabled = false
    private var outputGainRevision: UInt64 = 0
    private var lectorVolume = 1.0
    private struct FrozenRun {
        let selection: LiveSelection; let model: String; let voice: String; let spec: PromptCatalog.Spec
    }
    private var frozenRun: FrozenRun?
    private var mode: LiveMode { frozenRun?.selection.mode ?? .translatedCaptions }
    var active: Bool { gate.phase == .running || gate.phase == .preparing || gate.phase == .stopping }
    var hasSession: Bool { gate.identity != nil }
    private var remainingDailySeconds: Int { usage.remainingSeconds }

    init(runtime: any MobileRuntime, media: any MobileMedia, capture: any MobileCapture,
         audioSession: any MobileAudioSession, catalog: PromptCatalog, languageCodes: Set<String>,
         isLite: Bool, usage: MobileUsageAccounting, usageNow: @escaping @Sendable () -> UsageInstant,
         automaticUsageUpdates: Bool, freshCredentials: @escaping () async throws -> ChatGPTCredentials) {
        self.runtime = runtime; self.media = media; self.capture = capture; self.audioSession = audioSession
        self.catalog = catalog; self.languageCodes = languageCodes; self.isLite = isLite; self.usage = usage
        self.freshCredentials = freshCredentials
        usageDeadline = UsageDeadlineGate(now: { usageNow().uptime }, automaticTimer: automaticUsageUpdates)
        eventTask = Task { [weak self, runtime] in
            for await event in runtime.events { guard let self else { break }; self.receive(event) }
            if let self, self.active { self.stop(failure: "RUNTIME_EVENT_STREAM_CLOSED") }
        }
        if isLite && automaticUsageUpdates {
            usageTicker = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(250)) }
                    catch { return }
                    guard let self else { return }
                    self.refreshUsage()
                }
            }
        }
    }

    /// Synchronous fencing precedes every await in the facade's logout action.
    func prepareForSignOut() {
        signingOut = true
        readiness.beginClosing()
        startTask?.cancel(); pauseAfterClose = false
        if active { gate.stopping() }
        let failure = muteOutputAndRestoreOriginal()
        if let identity = gate.identity { sessionClosure.noteFailure(failure, for: identity) }
        statusKey = .signingOut
    }

    func finishSignOutCleanup() async throws {
        // A cancelled preparation can still be returning from a native operation.
        await startTask?.value
        if let identity = gate.identity {
            await close(identity, failure: nil, pause: false)
        }
        guard !captureCleanupPending else { throw RuntimeFailure(code: "CAPTURE_STOP_NOT_CONFIRMED") }
        if let failure = sessionClosure.current?.audioFailure { throw RuntimeFailure(code: failure) }
    }

    func finishSignOutAttempt() { signingOut = false; changed() }

    /// Called only after the account owner confirms credential deletion.
    func reset() {
        gate = SessionGate(); sessionClosure.reset(); busy = false; paused = false; frozenRun = nil
        signingOut = false; pauseStatusKey = .paused
        startTask = nil; startEvidence = LiveStartEvidence(); pauseAfterClose = false; usageBlockedEpoch = nil
        original = ""; translated = ""; originalPrefix = ""; translatedPrefix = ""
        sourceLedger = SourceLedger(); translationLedger = TranslationLedger()
        offer = nil; readiness = LiveReadiness()
        errorCode = nil; technicalDetails = ""; statusKey = .ready
        outputActivity = false; outputActivitySequence = -1; outputReady = false; outputEnabled = false
    }

    func setLectorVolume(_ value: Double) {
        guard value.isFinite, !signingOut else { return }
        lectorVolume = value
        outputGainRevision &+= 1
        if lectorVolume == 0 {
            outputEnabled = false
            do { try reconcileAudioPriority() }
            catch { stop(failure: "AUDIO_PRIORITY_FAILED"); return }
        }
        guard mode == .lector, let identity = gate.identity, gate.acceptsAudio(identity) else { return }
        Task { [weak self] in
            guard let self, gate.acceptsAudio(identity), !signingOut else { return }
            do { try await applyOutputVolume(identity) }
            catch { stop(failure: "AUDIO_PRIORITY_FAILED") }
        }
    }

    func stopSession(pause: Bool) { stop(pause: pause) }
    private func changed() { onChange?() }
    private func applyOutputVolume(_ identity: SessionIdentity) async throws {
        guard outputReady, gate.acceptsAudio(identity), !signingOut else { return }
        let revision = outputGainRevision
        let gain = mode == .lector ? lectorVolume : 0
        await media.setOutputGain(gain)
        guard revision == outputGainRevision, outputReady, gate.acceptsAudio(identity), !signingOut else { return }
        outputEnabled = gain > 0
        try reconcileAudioPriority()
    }
    private func reconcileAudioPriority() throws {
        let audibleNarrator = gate.phase == .running && mode == .lector && !signingOut &&
            outputReady && outputEnabled && lectorVolume > 0 && outputActivity
        try audioSession.setDucking(audibleNarrator)
    }
    /// Restore before waiting for capture/provider cleanup; never recursively Stop
    /// when the system rejects an audio-session change.
    private func muteOutputAndRestoreOriginal() -> String? {
        media.muteNow(); outputGainRevision &+= 1
        usageDeadline.invalidate()
        let usageFailure = endUsage()
        outputReady = false; outputEnabled = false; outputActivity = false
        do { try audioSession.setDucking(false); return usageFailure }
        catch { return "AUDIO_PRIORITY_FAILED" }
    }
    private func audioInterrupted(_ code: String, identity: SessionIdentity) {
        guard gate.identity == identity, gate.phase == .preparing || gate.phase == .running,
              !signingOut else { return }
        if code == "audio_route_disconnected" {
            // ScreenCaptureKit input is independent of the playback device.
            // Captions are silent; a narrator must not move to speakers without consent.
            let log = Logger(subsystem: "pl.fielvio.captionvoxmobile", category: "AudioRoute")
            if mode == .lector {
                log.notice("Output device disconnected; pausing narrator for manual resume")
                stop(pause: true, pauseStatus: .audioRoutePaused)
            } else {
                log.notice("Output device disconnected; continuing ScreenCaptureKit captions")
            }
        } else { stop(failure: code) }
    }
    private func captureStopped(_ code: String, identity: SessionIdentity) {
        guard gate.acceptsAudio(identity), !signingOut else { return }
        // This system code also covers an explicit sharing stop. Preserve the
        // session selection, but always require an explicit Resume afterwards.
        if code == "capture_stopped_-3817" {
            stop(pause: true, pauseStatus: .capturePaused)
        } else { stop(failure: code) }
    }
    func refreshUsage() {
        guard isLite, !usage.unavailable else { return }
        let previousRemaining = remainingDailySeconds
        // Status/error mutations notify through their own properties. Accounting
        // ticks need a separate update only when the displayed balance changes.
        defer { if remainingDailySeconds != previousRemaining { changed() } }
        let previousDay = usage.dayStart ?? .distantPast
        do {
            let exhausted = try usage.refresh()
            if exhausted, let identity = gate.identity {
                finishUsageLimit(identity)
            } else if usage.isRunning, let identity = gate.identity {
                usageDeadline.refresh(epoch: identity.epoch, remainingSeconds: usage.deadlineAllowance,
                    renewedDay: (usage.dayStart ?? .distantPast) > previousDay)
            } else if remainingDailySeconds > 0, statusKey == .liteLimitReached, !active {
                statusKey = paused ? .paused : .ready
            }
        } catch { usageStorageFailed() }
    }

    private func beginUsage(_ identity: SessionIdentity) throws {
        guard isLite else { return }
        defer { changed() }
        guard try !usage.begin() else {
            usageBlockedEpoch = identity.epoch
            throw RuntimeFailure(code: "LITE_DAILY_LIMIT_REACHED")
        }
        usageDeadline.activate(epoch: identity.epoch, remainingSeconds: usage.deadlineAllowance) { [weak self, media] in
            // The deadline lock fences PCM before the MainActor handles presentation.
            media.muteNow()
            Task { @MainActor [weak self] in self?.finishUsageLimit(identity) }
        }
    }

    private func endUsage() -> String? {
        guard isLite else { return nil }
        defer { changed() }
        do {
            let exhausted = try usage.end()
            if exhausted { usageBlockedEpoch = gate.identity?.epoch }
            return exhausted ? "LITE_DAILY_LIMIT_REACHED" : nil
        } catch {
            usageBlockedEpoch = gate.identity?.epoch
            return "LITE_USAGE_UNAVAILABLE"
        }
    }

    private func finishUsageLimit(_ identity: SessionIdentity) {
        guard isLite, gate.identity == identity, gate.phase != .finished else { return }
        usageBlockedEpoch = identity.epoch
        stop(failure: "LITE_DAILY_LIMIT_REACHED")
    }

    private func usageStorageFailed() {
        usageBlockedEpoch = gate.identity?.epoch
        usageDeadline.invalidate(); media.muteNow()
        if active || paused { stop(failure: "LITE_USAGE_UNAVAILABLE") }
        else { reportFailure("LITE_USAGE_UNAVAILABLE") }
    }
    func start(preferences: MobilePreferences, model: String, resuming: Bool) {
        refreshUsage()
        guard !active, !busy, !signingOut, resuming == paused,
              !isLite || (!usage.unavailable && remainingDailySeconds > 0) else { return }
        lectorVolume = preferences.lectorVolume
        let selection = resuming ? frozenRun?.selection ?? preferences.selection : preferences.selection
        do {
            try selection.validate(codes: languageCodes)
            let run: FrozenRun
            if resuming, let previous = frozenRun { run = previous }
            else { run = FrozenRun(selection: selection, model: model, voice: preferences.voice, spec: try catalog.spec(selection)) }
            let spec = run.spec; frozenRun = run
            let identity = try gate.begin()
            sessionClosure.begin(identity)
            usageBlockedEpoch = nil
            busy = true; paused = false; pauseAfterClose = false; errorCode = nil; technicalDetails = ""; statusKey = .connecting
            originalPrefix = resuming && !original.isEmpty ? original + "\n" : ""
            translatedPrefix = resuming && !translated.isEmpty ? translated + "\n" : ""
            if !resuming { original = ""; translated = "" }
            sourceLedger = SourceLedger(); translationLedger = TranslationLedger()
            offer = nil
            let readiness = LiveReadiness()
            self.readiness = readiness
            providerReceipt = nil; inputDrained = false
            let startEvidence = LiveStartEvidence()
            self.startEvidence = startEvidence
            outputActivity = false; outputActivitySequence = -1; outputReady = false; outputEnabled = false
            startTask = Task { [weak self] in
                guard let self else { return }
                do {
                    let auth = try await freshCredentials()
                    try Task.checkCancellation()
                    audioSession.onInterrupted = { [weak self] code in
                        Task { @MainActor in self?.audioInterrupted(code, identity: identity) }
                    }
                    try audioSession.activate(lector: selection.mode == .lector)
                    try await media.create(capacity: UInt32(catalog.input.maximumInputSeconds * Double(catalog.input.sampleRate)), maximumAge: catalog.input.maximumInputAgeSeconds) { [weak self] value in
                        Task { @MainActor in self?.mediaEvent(value, identity: identity) }
                    }
                    try await readiness.wait(for: .offer, failure: { self.sessionClosure.current?.primaryFailure })
                    try Task.checkCancellation()
                    guard let offer else { throw RuntimeFailure(code: "RTC_OFFER_TIMEOUT") }
                    var configuration = spec.configuration; configuration["liveModel"] = .string(run.model); configuration["liveVoice"] = .string(run.voice)
                    sessionClosure.current?.providerStartAttempted = true
                    let result = try await startEvidence.request { try await self.runtime.request("live_start", [
                        "session_id": .string(identity.session), "epoch_id": .string(identity.epoch),
                        "access_token": .string(auth.accessToken), "account_id": .string(auth.accountID),
                        "sdp": .string(offer), "model": .string(run.model), "voice": .string(run.voice),
                        "mode": .string(selection.mode.rawValue), "instructions": .string(spec.baseInstructions),
                        "prompt": .string(spec.prompt), "initial_items": .array(spec.initialItems), "configuration": .object(configuration)
                    ], timeout: 30) }
                    try Task.checkCancellation()
                    guard let answer = result["sdp"]?.string else { throw RuntimeFailure(code: "RTC_ANSWER_MISSING") }
                    await media.command(["command": .string("answer"), "sdp": .string(answer)])
                    try await readiness.wait(for: .ready, failure: { self.sessionClosure.current?.primaryFailure })
                    try Task.checkCancellation()
                    try gate.connected(identity)
                    await media.command(["command": .string("start")])
                    try Task.checkCancellation()
                    guard gate.acceptsAudio(identity) else { throw MobileFailure.staleSession }
                    statusKey = .sharing
                    let limited = isLite
                    try await capture.start(pcm: { [weak self, media, usageDeadline] buffer in
                        // Never send PCM to MainActor or serialize it. Native Stop fencing is atomic.
                        if limited && !usageDeadline.permitsInput(epoch: identity.epoch) { return }
                        if !media.append(buffer.samples, captureTimestampSeconds: buffer.timestampSeconds) {
                            Task { @MainActor in
                                if let self, self.gate.acceptsAudio(identity) {
                                    self.technicalDetails = media.lastInputRejectionDetails ?? ""
                                    print("CVX_INPUT_REJECTION \(self.technicalDetails)")
                                    self.stop(failure: "MEDIA_INPUT_REJECTED")
                                }
                            }
                        }
                    }, onStopped: { [weak self] code in Task { @MainActor in self?.captureStopped(code, identity: identity) } })
                    try Task.checkCancellation()
                    guard gate.acceptsAudio(identity) else { throw MobileFailure.staleSession }
                    try beginUsage(identity)
                    outputReady = true
                    try await applyOutputVolume(identity)
                    try Task.checkCancellation()
                    guard gate.acceptsAudio(identity) else { throw MobileFailure.staleSession }
                    statusKey = .listening
                } catch {
                    if resuming, isCancellation(error), !Task.isCancelled, gate.acceptsAudio(identity) {
                        stop(pause: true)
                        return
                    }
                    if gate.identity == identity { await close(identity, failure: isCancellation(error) ? nil : safeCode(error), pause: false) }
                }
            }
        } catch { fail(error) }
    }
    func stop(failure: String? = nil, pause: Bool = false, pauseStatus: MobileStringKey = .paused) {
        if gate.phase == .finished, paused {
            paused = false; frozenRun = nil
            if let failure { reportFailure(failure) }
            else { statusKey = .completed }
            return
        }
        guard let identity = gate.identity, gate.phase != .finished else { return }
        readiness.beginClosing()
        sessionClosure.noteFailure(failure, for: identity)
        if gate.phase == .stopping {
            if !pause { pauseAfterClose = false }
            if sessionClosure.current?.localCleanupPending == true {
                Task { [weak self] in await self?.close(identity, failure: failure, pause: false) }
            }
            return
        }
        pauseAfterClose = pause; pauseStatusKey = pauseStatus; gate.stopping(); startTask?.cancel()
        let priorityFailure = muteOutputAndRestoreOriginal()
        statusKey = .stopping
        Task { [weak self] in await self?.close(identity, failure: failure ?? priorityFailure, pause: pause) }
    }
    private func close(_ identity: SessionIdentity, failure: String?, pause: Bool) async {
        guard gate.identity == identity else { return }
        readiness.beginClosing()
        await sessionClosure.run(identity, failure: failure) { [self] record in
            gate.stopping()
            record.noteFailure(muteOutputAndRestoreOriginal())
            if !record.captureStopped {
                do {
                    try await capture.stop()
                    record.captureStopped = true; record.captureCleanupPending = false
                } catch { record.captureCleanupPending = true }
            }
            if record.providerStartAttempted && !record.inputDrainAttempted {
                record.inputDrained = await media.drainedInput()
                record.inputDrainAttempted = true
            }
            if record.providerStartAttempted && record.providerReceipt == nil {
                do {
                    let result = try await runtime.request("live_stop", ["session_id": .string(identity.session), "epoch_id": .string(identity.epoch)], timeout: 35)
                    if record.providerReceipt == nil { record.providerReceipt = result }
                } catch {
                    record.requestFailure = safeCode(error)
                }
            }
            let needsDeactivation = !record.mediaClosed || record.audioFailure != nil
            if !record.mediaClosed {
                await media.close()
                record.mediaClosed = true
            }
            audioSession.onInterrupted = nil
            if needsDeactivation {
                do { try audioSession.deactivate(); record.audioFailure = nil }
                catch { record.audioFailure = "AUDIO_PRIORITY_FAILED" }
            }
            if !record.localCleanupPending { gate.finish(identity) }
            let failure = record.failureCode
            busy = false; paused = pauseAfterClose && failure == nil
            if !paused { frozenRun = nil }
            if let failure { reportFailure(failure) }
            else { statusKey = paused ? pauseStatusKey : .completed }
        }
    }
    private func mediaEvent(_ value: [String: JSONValue], identity: SessionIdentity) {
        guard gate.identity == identity, gate.phase != .finished else { return }
        switch value["type"]?.string {
        case "output.activity":
            guard gate.acceptsAudio(identity), let sequence = value["sequence"]?.integer,
                  sequence > outputActivitySequence, let active = value["active"]?.boolean else { return }
            outputActivitySequence = sequence; outputActivity = active
            do { try reconcileAudioPriority() }
            catch { stop(failure: "AUDIO_PRIORITY_FAILED") }
        case "input.stats":
            if let data = try? JSONEncoder().encode(value), let text = String(data: data, encoding: .utf8) {
                print("CVX_INPUT_STATS \(text)")
            }
        case "offer":
            guard !readiness.isClosing else { return }
            offer = value["sdp"]?.string
            if offer != nil { readiness.observeOffer() }
        case "connection":
            guard !readiness.isClosing else { return }
            readiness.observeConnection(value["detail"]?.string == "connected")
            if ["failed", "disconnected", "closed"].contains(value["detail"]?.string ?? "") { stop(failure: "RTC_DISCONNECTED") }
        case "channel":
            guard !readiness.isClosing else { return }
            let state = value["detail"]?.string ?? ""
            readiness.observeChannel(state == "open")
            if ["closing", "closed", "2", "3"].contains(state) { stop(failure: "RTC_CHANNEL_CLOSED") }
        case "error":
            if acceptsProviderFailure { stop(failure: value["code"]?.string == "RTC_NATIVE_EVENT_INVALID" ? "RTC_NATIVE_EVENT_INVALID" : "RTC_MEDIA_FAILED") }
        case "data":
            do {
                guard let raw = value["event"]?.string else { throw RuntimeFailure(code: "RTC_EVENT_INVALID") }
                let event = try LiveControlEventDecoder.decode(raw, source: .dataChannel)
                let signal = readiness.observePayload(event, source: .dataChannel)
                switch signal {
                case .invalid where !readiness.isClosing: stop(failure: "LIVE_READINESS_EVENT_INVALID"); return
                case .closed where !readiness.isClosing: stop(failure: "LIVE_CLOSED_UNEXPECTEDLY"); return
                case .providerError where acceptsProviderFailure: stop(failure: "RTC_PROVIDER_FAILED"); return
                default: break
                }
                sourceEvent(event, identity: identity)
            } catch {
                readiness.observeMalformedPayload()
                if !readiness.isClosing { stop(failure: "RTC_EVENT_INVALID") }
            }
        default: break
        }
    }
    /// Preserve real failures reported during normal cleanup. A failed readiness
    /// wait fences competing errors before its caller records the original cause.
    private var acceptsProviderFailure: Bool { !readiness.isClosing || gate.phase == .stopping }
    private func acceptsSessionText(_ identity: SessionIdentity) -> Bool {
        guard gate.acceptsText(identity), usageBlockedEpoch != identity.epoch else { return false }
        // Keep normal Stop finalization, but independently fence live text at the
        // same deadline as PCM instead of waiting for a queued UI timer callback.
        if isLite, usage.isRunning {
            return usageDeadline.permitsInput(epoch: identity.epoch)
        }
        return true
    }
    private func sourceEvent(_ event: [String: JSONValue], identity: SessionIdentity) {
        guard acceptsSessionText(identity) else { return }
        do {
            switch event["type"]?.string {
            case "input_transcript.added":
                guard let item = event["item"]?.object, let id = item["id"]?.string, let text = item["text"]?.string else { throw MobileFailure.invalidTranscript }
                try sourceLedger.append(id: id, text: text, sequence: event["seq"]?.integer)
                original = originalPrefix + sourceLedger.text
            case "input_turn.done": if let turn = event["turnId"]?.string { sourceLedger.turnEnded(id: turn) }
            case "turn.done":
                if let turn = event["turn"]?.object, turn["role"]?.string == "user", let id = turn["id"]?.string { sourceLedger.turnEnded(id: id) }
            default: break
            }
        } catch { stop(failure: "TRANSCRIPT_INTEGRITY_FAILED") }
    }
    private func receive(_ event: [String: JSONValue]) {
        guard let identity = gate.identity, gate.phase != .finished else { return }
        let payload: [String: JSONValue]
        switch RuntimeSignal.route(event, for: identity) {
        case .ignore: return
        case .failure(let code): if acceptsProviderFailure { stop(failure: code) }; return
        case .closed(let receipt):
            providerReceipt = receipt
            let unexpected = startEvidence.observeTerminal()
            if gate.phase != .stopping, !readiness.isClosing, unexpected { stop(failure: "LIVE_CLOSED_UNEXPECTEDLY") }
            return
        case .payload(let value): payload = value
        }
        let signal = readiness.observePayload(payload, source: .sideband)
        switch signal {
        case .invalid where !readiness.isClosing: stop(failure: "LIVE_READINESS_EVENT_INVALID"); return
        case .closed where !readiness.isClosing: stop(failure: "LIVE_CLOSED_UNEXPECTEDLY"); return
        case .providerError where acceptsProviderFailure: stop(failure: "LIVE_PROVIDER_FAILED"); return
        default: break
        }
        switch payload["type"]?.string ?? payload["event"]?.string {
        case "output_transcript.added":
            if acceptsSessionText(identity), let item = payload["item"]?.object, let delta = item["text"]?.string, let id = item["id"]?.string {
                if !translationLedger.delta(delta, id: id) { stop(failure: "TRANSLATION_INTEGRITY_FAILED") }
                translated = translatedPrefix + translationLedger.text
            }
        case "turn.done":
            if acceptsSessionText(identity), let turn = payload["turn"]?.object, turn["role"]?.string == "assistant", let text = turn["transcript"]?.string, let id = turn["id"]?.string {
                if !translationLedger.final(text, turnID: id) { stop(failure: "TRANSLATION_INTEGRITY_FAILED") }
                translated = translatedPrefix + translationLedger.text
            }
        default: break
        }
    }
    private func safeCode(_ error: Error) -> String {
        if let failure = error as? RuntimeFailure { return failure.code }
        if let failure = error as? CaptureError { return failure.rawValue }
        if let failure = error as? MobileFailure, failure == .unsupportedPair { return "LANGUAGE_PAIR_UNSUPPORTED" }
        return "LIVE_OPERATION_FAILED"
    }
    private func reportFailure(_ code: String) {
        errorCode = code == "LITE_DAILY_LIMIT_REACHED" ? nil : code
        statusKey = MobileErrorMessage.key(for: code)
    }
    private func fail(_ error: Error) {
        if isCancellation(error) { return }
        reportFailure(safeCode(error))
    }
    private func isCancellation(_ error: Error) -> Bool { error is CancellationError || (error as? RuntimeFailure)?.code == "CANCELLED" || (error as? CaptureError) == .cancelled }
}
