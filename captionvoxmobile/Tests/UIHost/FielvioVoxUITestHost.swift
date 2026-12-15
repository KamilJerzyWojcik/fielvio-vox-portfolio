import SwiftUI
import UIKit

@main
struct FielvioVoxUITestHost: App {
    @StateObject private var model = FixtureScreenModel()
    @State private var language = FixtureScreenModel.initialLanguage
    private let arguments = ProcessInfo.processInfo.arguments
    init() {
        let fixture = FixtureScreenModel()
        _model = StateObject(wrappedValue: fixture)
        if let index = arguments.firstIndex(of: "--fixture-paste-phone"), arguments.indices.contains(index + 1) {
            UIPasteboard.general.string = arguments[index + 1]
        }
    }
    private var supportedCodes: Set<String> { Set(model.languages.map(\.code)) }
    private var languageChoice: Binding<String> {
        Binding(get: { MobileLanguagePreference.normalizedChoice(language, supportedCodes: supportedCodes) ?? language },
                set: { language = MobileLanguagePreference.normalizedChoice($0, supportedCodes: supportedCodes) ?? $0 })
    }
    var body: some Scene {
        WindowGroup {
            MobileRootView(model: model, language: languageChoice)
                .environment(\.locale, Locale(identifier: MobileLanguagePreference.localeIdentifier(
                    choice: language, preferredLanguages: FixtureScreenModel.preferredLanguages, supportedCodes: supportedCodes)))
                .onAppear { normalizeLanguage() }
                .onChange(of: language) { _, _ in normalizeLanguage() }
                .environment(\.dynamicTypeSize, fixtureTextSize)
                .environment(\._accessibilityReduceMotion, arguments.contains("--fixture-reduce-motion"))
                .preferredColorScheme(arguments.contains("--fixture-dark") ? .dark : .light)
                .modifier(FixtureBounds(compact: arguments.contains("--fixture-small")))
                .environment(\.openURL, OpenURLAction { url in
                    model.openedURL = url
                    return .handled
                })
                .alert("Opened URL", isPresented: Binding(get: { model.openedURL != nil }, set: { if !$0 { model.openedURL = nil } })) {
                    Button("OK") { model.openedURL = nil }
                } message: { Text(model.openedURL?.absoluteString ?? "") }
        }
    }
    private var fixtureTextSize: DynamicTypeSize {
        if arguments.contains("--fixture-large") { return .accessibility5 }
        guard let index = arguments.firstIndex(of: "--fixture-text-size"), arguments.indices.contains(index + 1) else { return .large }
        return arguments[index + 1] == "xxxLarge" ? .xxxLarge : .accessibility1
    }
    private func normalizeLanguage() {
        if let normalized = MobileLanguagePreference.normalizedChoice(language, supportedCodes: supportedCodes), normalized != language {
            language = normalized
        }
    }
}

private struct FixtureBounds: ViewModifier {
    let compact: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    func body(content: Content) -> some View {
        if compact {
            content.frame(maxWidth: verticalSizeClass == .compact ? 667 : 375,
                          maxHeight: verticalSizeClass == .compact ? 375 : 667).clipped()
                .accessibilityElement(children: .contain).accessibilityIdentifier("fixtureBounds")
        }
        else { content }
    }
}

// This target does not compile MobileModel, authentication, capture or native media.
@MainActor
final class FixtureScreenModel: MobileScreenModel {
    static var initialLanguage: String {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--fixture-language"), args.indices.contains(index + 1) else { return "pl" }
        return args[index + 1]
    }
    static var preferredLanguages: [String] {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--fixture-system-languages"), args.indices.contains(index + 1) else { return Locale.preferredLanguages }
        return args[index + 1].split(separator: ",").map(String.init)
    }
    @Published var signedIn = !ProcessInfo.processInfo.arguments.contains("--fixture-signed-out")
    @Published var loginBusy = false
    @Published var signOutBusy = false
    @Published var audioConsentRequested = false
    private var audioConsentAllowed = !ProcessInfo.processInfo.arguments.contains("--fixture-no-audio-consent")
    @Published var deviceCode: String?
    @Published var preferences = MobilePreferences()
    @Published var active = false
    @Published var paused = false
    @Published var statusKey: MobileStringKey = .ready
    @Published var errorCode: String?
    @Published var openedURL: URL?
    let isLite = ProcessInfo.processInfo.arguments.contains("--fixture-lite")
    @Published var remainingDailySeconds = 300
    let fullVersionURL: URL? = ProcessInfo.processInfo.arguments.contains("--fixture-full-url")
        ? URL(string: "https://example.test/captionvox-full") : nil
    @Published var original = "A ticket costs thirty dollars, not thirteen. The meeting starts on Tuesday at nine fifteen. Bring three documents. The room number is twenty-four, not forty-two."
    @Published var translated = "Bilet kosztuje trzydzieści dolarów, nie trzynaście. Spotkanie zaczyna się we wtorek o dziewiątej piętnaście. Przynieś trzy dokumenty. Numer sali to dwadzieścia cztery, nie czterdzieści dwa."
    let languages: [LanguageRegistry.Language]
    let voiceNames = ["juniper", "maple", "spruce", "ember", "vale", "breeze", "arbor", "sol", "cove"]
    private let anchor: String
    private var codes: Set<String> { Set(languages.map(\.code)) }
    var mode: LiveMode { preferences.mode }
    var source: String { preferences.source }
    var target: String { preferences.target }
    var voice: String { preferences.voice }
    var captionFontSize: Double { preferences.captionFontSize }
    var captionBackgroundOpacity: Double { preferences.captionBackgroundOpacity }
    var lectorVolume: Double { preferences.lectorVolume }
    var availableTargets: [LanguageRegistry.Language] { languages.filter { preferences.targetCodes(codes: codes).contains($0.code) } }
    var canStart: Bool { signedIn && !active && !signOutBusy && (!isLite || remainingDailySeconds > 0) }
    var selectionLocked: Bool { active || paused || signOutBusy }
    var canSwapLanguages: Bool { !selectionLocked && mode != .captions }
    init() {
        let registry = try! MobileResources.read("languages", as: LanguageRegistry.self)
        languages = registry.languages; anchor = registry.translationAnchor
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--fixture-remaining"), arguments.indices.contains(index + 1) {
            remainingDailySeconds = Int(arguments[index + 1]) ?? 300
        }
        if ProcessInfo.processInfo.arguments.contains("--fixture-lector") { preferences.mode = .lector }
        if ProcessInfo.processInfo.arguments.contains("--fixture-active") { active = true; statusKey = .listening }
        if arguments.contains("--fixture-capture-paused") { active = false; paused = true; statusKey = .capturePaused }
        if arguments.contains("--fixture-route-paused") { active = false; paused = true; statusKey = .audioRoutePaused }
        if arguments.contains("--fixture-store") {
            // The same built-in preview used by caption settings; no simulated Live result.
            original = ""
            translated = ""
            preferences.source = Self.initialLanguage == "en" ? "pl" : "en"
            preferences.target = Self.initialLanguage
            preferences.captionFontSize = 44
        }
        if ProcessInfo.processInfo.arguments.contains("--fixture-auth-retry") {
            signedIn = false; statusKey = .loginRetry; errorCode = "AUTH_LOGIN_FAILED"
        }
        if isLite && remainingDailySeconds == 0 { statusKey = .liteLimitReached }
    }
    func signIn() { deviceCode = "ABCD-EFGH"; loginBusy = false; errorCode = nil }
    func completeLogin() {
        if ProcessInfo.processInfo.arguments.contains("--fixture-auth-pending") {
            loginBusy = true; statusKey = .confirmingLogin
        } else { deviceCode = nil; signedIn = true; statusKey = .ready }
    }
    func cancelLogin() { deviceCode = nil; loginBusy = false }
    func signOut() { active = false; paused = false; signedIn = false; deviceCode = nil; original = ""; translated = "" }
    func selectMode(_ value: LiveMode) { guard !selectionLocked else { return }; preferences.selectMode(value, codes: codes, anchor: anchor) }
    func selectSource(_ value: String) { guard !selectionLocked else { return }; preferences.selectSource(value, codes: codes, anchor: anchor) }
    func selectTarget(_ value: String) { guard !selectionLocked else { return }; preferences.selectTarget(value, codes: codes, anchor: anchor) }
    func swapLanguages() { guard canSwapLanguages else { return }; preferences.swapLanguages(codes: codes, anchor: anchor) }
    func selectVoice(_ value: String) { guard !selectionLocked else { return }; preferences.voice = value }
    func setCaptionFontSize(_ value: Double) { preferences.captionFontSize = value }
    func setCaptionBackgroundOpacity(_ value: Double) { preferences.captionBackgroundOpacity = value }
    func setLectorVolume(_ value: Double) { preferences.lectorVolume = value }
    func start(resuming: Bool) {
        guard audioConsentAllowed else { audioConsentRequested = true; return }
        active = true; paused = false; statusKey = .listening
    }
    func respondToAudioConsent(allow: Bool) {
        let requested = audioConsentRequested
        audioConsentRequested = false
        guard requested, allow, signedIn else { return }
        audioConsentAllowed = true
        start(resuming: false)
    }
    func stopSession(pause: Bool) { active = false; paused = pause; statusKey = pause ? .paused : .completed }
}
