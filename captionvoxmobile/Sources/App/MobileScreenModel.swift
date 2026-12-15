import SwiftUI

/// The screens consume presentation state and explicit user actions. Test hosts
/// implement this boundary without linking authentication or media services.
@MainActor
protocol MobileScreenModel: ObservableObject {
    var signedIn: Bool { get }
    var loginBusy: Bool { get }
    var signOutBusy: Bool { get }
    var audioConsentRequested: Bool { get }
    var deviceCode: String? { get }
    var mode: LiveMode { get }
    var source: String { get }
    var target: String { get }
    var voice: String { get }
    var languages: [LanguageRegistry.Language] { get }
    var availableTargets: [LanguageRegistry.Language] { get }
    var voiceNames: [String] { get }
    var active: Bool { get }
    var paused: Bool { get }
    var canStart: Bool { get }
    var selectionLocked: Bool { get }
    var canSwapLanguages: Bool { get }
    var statusKey: MobileStringKey { get }
    var errorCode: String? { get }
    var original: String { get }
    var translated: String { get }
    var captionFontSize: Double { get }
    var captionBackgroundOpacity: Double { get }
    var lectorVolume: Double { get }
    var isLite: Bool { get }
    var remainingDailySeconds: Int { get }
    var fullVersionURL: URL? { get }
    func signIn()
    func completeLogin()
    func cancelLogin()
    func signOut()
    func respondToAudioConsent(allow: Bool)
    func selectMode(_ value: LiveMode)
    func selectSource(_ value: String)
    func selectTarget(_ value: String)
    func swapLanguages()
    func selectVoice(_ value: String)
    func setCaptionFontSize(_ value: Double)
    func setCaptionBackgroundOpacity(_ value: Double)
    func setLectorVolume(_ value: Double)
    func start(resuming: Bool)
    func stopSession(pause: Bool)
}
