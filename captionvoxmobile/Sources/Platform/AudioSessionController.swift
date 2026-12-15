import AVFoundation

/// The media renderer must never activate a recording-capable audio session.
@MainActor
public final class AudioSessionController {
    public var onInterrupted: (@Sendable (String) -> Void)?
    private var active = false
    private var generation: UInt64 = 0
    private var ducking: Bool? = false
    private var observers: [NSObjectProtocol] = []
    public init() {}

    static func isUnexpectedDeactivation(_ source: AVAudioSession.DeactivationSource?) -> Bool {
        source != .app
    }
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    public func activate(lector: Bool) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
        active = true; ducking = false
        if observers.isEmpty {
            generation &+= 1
            let activation = generation
            observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.didBecomeInactiveNotification, object: session, queue: .main) { [weak self] event in
                let context = event.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                Task { @MainActor [weak self] in
                    guard let self, self.active, self.generation == activation,
                          Self.isUnexpectedDeactivation(context?.source) else { return }
                    self.onInterrupted?("audio_interrupted")
                }
            })
            observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.active, self.generation == activation else { return }
                    self.onInterrupted?("audio_services_reset")
                }
            })
            observers.append(NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] event in
                guard let reason = event.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                Task { @MainActor [weak self] in
                    guard let self, self.active, self.generation == activation else { return }
                    self.onInterrupted?("audio_route_disconnected")
                }
            })
        }
        #endif
    }
    public func setDucking(_ enabled: Bool) throws {
        #if os(iOS)
        guard active, ducking != enabled else { return }
        do {
            var options: AVAudioSession.CategoryOptions = [.mixWithOthers]
            if enabled { options.insert(.duckOthers) }
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: options)
            ducking = enabled
        } catch {
            // A failed category change has an uncertain effect. A later restore
            // must attempt the category write instead of trusting cached state.
            ducking = nil
            throw RuntimeFailure(code: "AUDIO_PRIORITY_FAILED")
        }
        #endif
    }
    public func deactivate() throws {
        #if os(iOS)
        guard active else { return }
        generation &+= 1
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        // The renderer has already closed. Even if restoring the category fails,
        // complete deactivation so other audio is no longer ducked by this session.
        try? setDucking(false)
        try AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        active = false; ducking = false
        #endif
    }
}
