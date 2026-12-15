import Foundation
import SwiftUI

/// Composition and screen-facing actions. Account, settings, usage accounting and
/// live-session lifecycle each retain their own state and publish through this facade.
@MainActor
final class MobileModel: NSObject, MobileScreenModel {
    private let services: MobileServices
    private let authentication: MobileAuthentication
    private var settings: MobileSettings?
    private var usage: MobileUsageAccounting?
    private var live: MobileLiveSession?
    private var releaseConfiguration = MobileReleaseConfiguration()
    private var compositionFailure: String?
    private var actionFailure: String? { didSet { objectWillChange.send() } }
    private var signOutTask: Task<Void, Never>?
    private var pendingConsentResume: Bool?

    @Published var model = "gpt-live-1-codex"
    @Published private(set) var signOutBusy = false
    @Published private(set) var audioConsentRequested = false
    @Published private(set) var voiceNames = ["sol"]
    @Published private(set) var languages: [LanguageRegistry.Language] = []
    private(set) var translationAnchor = ""

    private var preferences: MobilePreferences { settings?.snapshot ?? MobilePreferences() }
    private var languageCodes: Set<String> { Set(languages.map(\.code)) }
    var mode: LiveMode { preferences.mode }
    var source: String { preferences.source }
    var target: String { preferences.target }
    var voice: String { preferences.voice }
    var captionFontSize: Double { preferences.captionFontSize }
    var captionBackgroundOpacity: Double { preferences.captionBackgroundOpacity }
    var lectorVolume: Double { preferences.lectorVolume }
    var isLite: Bool { releaseConfiguration.edition == .lite }
    var fullVersionURL: URL? { releaseConfiguration.fullVersionURL }
    var remainingDailySeconds: Int { usage?.remainingSeconds ?? Int(DailyUsageBudget.dailyLimitSeconds) }
    var signedIn: Bool { authentication.signedIn }
    var loginBusy: Bool { authentication.loginBusy }
    var deviceCode: String? { authentication.deviceCode }
    var verificationURL: URL? { authentication.verificationURL }
    var busy: Bool { live?.busy ?? false }
    var active: Bool { live?.active ?? false }
    var paused: Bool { live?.paused ?? false }
    var original: String { live?.original ?? "" }
    var translated: String { live?.translated ?? "" }
    var technicalDetails: String { live?.technicalDetails ?? "" }
    var nativeAvailable: Bool { services.runtimeAvailable && services.mediaAvailable }
    var selectionLocked: Bool { active || paused || signOutBusy }
    var canStart: Bool {
        !active && !busy && !loginBusy && !signOutBusy && signedIn && live != nil && nativeAvailable &&
            services.captureSupported() && (!isLite || (usage?.unavailable == false && remainingDailySeconds > 0))
    }
    var canSwapLanguages: Bool {
        !selectionLocked && mode != .captions && (try? preferences.selection.validate(codes: languageCodes)) != nil
    }
    var availableTargets: [LanguageRegistry.Language] {
        let allowed = preferences.targetCodes(codes: languageCodes)
        return languages.filter { allowed.contains($0.code) }
    }
    var statusKey: MobileStringKey { presentation.status }
    var errorCode: String? { presentation.error }

    /// A single derivation keeps status and its error tied to the same owner.
    private var presentation: (status: MobileStringKey, error: String?) {
        if let code = compositionFailure ?? actionFailure { return failurePresentation(code) }
        if signOutBusy { return (.signingOut, nil) }
        if signedIn, let live, live.hasSession || live.errorCode != nil {
            return (live.statusKey, live.errorCode)
        }
        if !signedIn, loginBusy || deviceCode != nil || authentication.errorCode != nil {
            return (authentication.statusKey, authentication.errorCode)
        }
        if usage?.unavailable == true { return failurePresentation("LITE_USAGE_UNAVAILABLE") }
        if !nativeAvailable { return (.runtimeUnavailable, signedIn ? "MEDIA_UNAVAILABLE" : nil) }
        if !services.captureSupported() { return failurePresentation("SYSTEM_CAPTURE_UNAVAILABLE") }
        if !signedIn { return (authentication.statusKey, authentication.errorCode) }
        if isLite && remainingDailySeconds == 0 { return (.liteLimitReached, nil) }
        return (.ready, nil)
    }

    override convenience init() { self.init(services: .live, preferenceStore: MobilePreferenceStore()) }

    init(services: MobileServices, preferenceStore: MobilePreferenceStore) {
        self.services = services
        authentication = MobileAuthentication(runtime: services.runtime, credentials: services.credentials,
            authBrowser: services.authBrowser, waitForAuthConfirmation: services.waitForAuthConfirmation,
            runtimeAvailable: services.runtimeAvailable)
        super.init()
        do {
            releaseConfiguration = try services.releaseConfiguration()
            let (registry, catalog) = try services.resources()
            languages = registry.languages; translationAnchor = registry.translationAnchor
            model = catalog.defaults.model
            settings = MobileSettings(store: preferenceStore, codes: languageCodes, anchor: translationAnchor)
            // A recoverable account-read failure must not prevent construction of
            // the independent settings, usage and session owners for a later login.
            do { try authentication.restore() }
            catch { actionFailure = (error as? RuntimeFailure)?.code ?? "RESOURCE_OR_KEYCHAIN_FAILURE" }
            let accounting = MobileUsageAccounting(edition: releaseConfiguration.edition,
                store: services.usageStore, now: services.usageNow, calendar: services.usageCalendar)
            usage = accounting
            let account = authentication
            live = MobileLiveSession(runtime: services.runtime, media: services.media, capture: services.capture,
                audioSession: services.audioSession, catalog: catalog, languageCodes: languageCodes,
                isLite: isLite, usage: accounting, usageNow: services.usageNow,
                automaticUsageUpdates: services.automaticUsageUpdates,
                freshCredentials: { try await account.freshCredentials() })
        } catch { compositionFailure = (error as? RuntimeFailure)?.code ?? "RESOURCE_OR_KEYCHAIN_FAILURE" }
        authentication.onChange = { [weak self] _ in self?.objectWillChange.send() }
        settings?.onChange = { [weak self] _ in self?.objectWillChange.send() }
        live?.onChange = { [weak self] in self?.objectWillChange.send() }
        Task { [weak self] in await self?.readVoices() }
    }

    private func readVoices() async {
        guard services.runtimeAvailable, let result = try? await services.runtime.request("capabilities") else { return }
        if case .array(let entries) = result["voices"] {
            let names = entries.compactMap { $0.string ?? $0.object?["id"]?.string }
            if !names.isEmpty { voiceNames = names }
        }
    }

    func signIn() {
        guard !loginBusy, !active, !signOutBusy, !signedIn else { return }
        actionFailure = nil
        authentication.signIn()
    }

    func completeLogin() {
        guard !signOutBusy else { return }
        authentication.completeLogin()
    }

    func cancelLogin() {
        if !signedIn { actionFailure = nil }
        authentication.cancelLogin()
    }

    func signOut() {
        guard signedIn, !signOutBusy else { return }
        respondToAudioConsent(allow: false)
        signOutBusy = true; actionFailure = nil
        authentication.cancelLogin()
        live?.prepareForSignOut()
        signOutTask = Task { [weak self] in
            guard let self else { return }
            defer {
                live?.finishSignOutAttempt()
                signOutBusy = false; signOutTask = nil
            }
            do {
                try await live?.finishSignOutCleanup()
                try authentication.clear()
                settings?.setAudioConsent(false)
                live?.reset()
            } catch { actionFailure = (error as? RuntimeFailure)?.code ?? "LIVE_OPERATION_FAILED" }
        }
    }

    func selectMode(_ value: LiveMode) {
        guard !selectionLocked else { return }
        settings?.selectMode(value)
    }
    func selectSource(_ value: String) {
        guard !selectionLocked else { return }
        settings?.selectSource(value)
    }
    func selectTarget(_ value: String) {
        guard !selectionLocked else { return }
        settings?.selectTarget(value)
    }
    func swapLanguages() {
        guard canSwapLanguages else { return }
        settings?.swapLanguages()
    }
    func selectVoice(_ value: String) {
        guard !selectionLocked else { return }
        settings?.selectVoice(value, allowedVoices: voiceNames)
    }
    func setCaptionFontSize(_ value: Double) { settings?.setCaptionFontSize(value) }
    func setCaptionBackgroundOpacity(_ value: Double) { settings?.setCaptionBackgroundOpacity(value) }
    func setLectorVolume(_ value: Double) {
        guard value.isFinite, !signOutBusy else { return }
        settings?.setLectorVolume(value)
        live?.setLectorVolume(lectorVolume)
    }
    func applicationActivityChanged(_ active: Bool) {
        if active { refreshUsage() }
    }
    func refreshUsage() { live?.refreshUsage() }
    func start(resuming: Bool = false) {
        refreshUsage()
        guard canStart else { return }
        guard preferences.audioConsentVersion == MobilePreferences.currentAudioConsentVersion else {
            pendingConsentResume = resuming
            audioConsentRequested = true
            return
        }
        actionFailure = nil
        live?.start(preferences: preferences, model: model, resuming: resuming)
    }
    func respondToAudioConsent(allow: Bool) {
        let resuming = pendingConsentResume
        pendingConsentResume = nil
        audioConsentRequested = false
        guard allow, let resuming, canStart else { return }
        settings?.setAudioConsent(true)
        start(resuming: resuming)
    }
    func stopSession(pause: Bool) {
        respondToAudioConsent(allow: false)
        live?.stopSession(pause: pause)
    }

    private func failurePresentation(_ code: String) -> (status: MobileStringKey, error: String?) {
        (MobileErrorMessage.key(for: code), code == "LITE_DAILY_LIMIT_REACHED" ? nil : code)
    }
}
