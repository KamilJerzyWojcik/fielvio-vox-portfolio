import Foundation
import AuthenticationServices
import UIKit

enum MobileAuthBrowserOutcome { case dismissed, failed }

@MainActor
protocol MobileAuthBrowser: AnyObject {
    func open(_ url: URL, completion: @escaping @MainActor (MobileAuthBrowserOutcome) -> Void) -> Bool
    func close()
}

@MainActor
private final class SystemAuthBrowser: NSObject, MobileAuthBrowser, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    func open(_ url: URL, completion: @escaping @MainActor (MobileAuthBrowserOutcome) -> Void) -> Bool {
        close()
        let browser = ASWebAuthenticationSession(url: url, callbackURLScheme: nil) { _, error in
            let cancelled = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
            Task { @MainActor in completion(error == nil || cancelled ? .dismissed : .failed) }
        }
        browser.presentationContextProvider = self
        session = browser
        return browser.start()
    }
    func close() { let browser = session; session = nil; browser?.cancel() }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return ASPresentationAnchor() }
        return scene.windows.first(where: \.isKeyWindow) ?? ASPresentationAnchor(windowScene: scene)
    }
}

protocol MobileRuntime: AnyObject, Sendable {
    var events: AsyncStream<[String: JSONValue]> { get }
    func request(_ op: String, _ params: [String: JSONValue], timeout: UInt64) async throws -> [String: JSONValue]
}
extension MobileRuntime {
    func request(_ op: String, _ params: [String: JSONValue] = [:]) async throws -> [String: JSONValue] {
        try await request(op, params, timeout: 30)
    }
}
extension RuntimeClient: MobileRuntime {}

protocol MobileMedia: AnyObject, Sendable {
    var lastInputRejectionDetails: String? { get }
    func create(capacity: UInt32, maximumAge: Double, event: @escaping @Sendable ([String: JSONValue]) -> Void) async throws
    func command(_ values: [String: JSONValue]) async
    @MainActor func setOutputGain(_ value: Double) async
    func append(_ samples: [Float], captureTimestampSeconds: Double?) -> Bool
    func muteNow()
    func close() async
    func drainedInput() async -> Bool
}
extension NativeMedia: MobileMedia {}

@MainActor
protocol MobileCapture: AnyObject {
    func start(pcm: @escaping @Sendable (CapturedPCM) -> Void, onStopped: @escaping @Sendable (String) -> Void) async throws
    func stop() async throws
}
extension ScreenCaptureService: MobileCapture {}

@MainActor
protocol MobileAudioSession: AnyObject {
    var onInterrupted: (@Sendable (String) -> Void)? { get set }
    func activate(lector: Bool) throws
    func setDucking(_ enabled: Bool) throws
    func deactivate() throws
}
extension AudioSessionController: MobileAudioSession {}

protocol MobileCredentials {
    func load() throws -> ChatGPTCredentials?
    func save(_ credentials: ChatGPTCredentials) throws
    func clear() throws
}
extension CredentialStore: MobileCredentials {}

@MainActor
struct MobileServices {
    let runtime: any MobileRuntime
    let media: any MobileMedia
    let capture: any MobileCapture
    let audioSession: any MobileAudioSession
    let credentials: any MobileCredentials
    let runtimeAvailable: Bool
    let mediaAvailable: Bool
    let captureSupported: () -> Bool
    let resources: () throws -> (LanguageRegistry, PromptCatalog)
    var authBrowser: any MobileAuthBrowser = SystemAuthBrowser()
    var waitForAuthConfirmation: @Sendable () async throws -> Void = { try await Task.sleep(for: .seconds(30)) }
    var releaseConfiguration: () throws -> MobileReleaseConfiguration = { MobileReleaseConfiguration() }
    var usageStore: any MobileUsageStore = DailyUsageStore()
    var usageNow: @Sendable () -> UsageInstant = { UsageInstant(date: Date(), uptime: ProcessInfo.processInfo.systemUptime) }
    var usageCalendar: () -> Calendar = { Calendar.autoupdatingCurrent }
    var automaticUsageUpdates = true

    static var live: MobileServices {
        var services = MobileServices(runtime: RuntimeClient(), media: NativeMedia(), capture: ScreenCaptureService(),
                       audioSession: AudioSessionController(), credentials: CredentialStore(),
                       runtimeAvailable: RuntimeClient.isAvailable, mediaAvailable: NativeMedia.isAvailable,
                       captureSupported: { ScreenCaptureService.isSupported }, resources: {
            (try MobileResources.read("languages", as: LanguageRegistry.self),
             try MobileResources.read("prompts", as: PromptCatalog.self))
        })
        services.releaseConfiguration = { try MobileReleaseConfiguration(info: Bundle.main.infoDictionary ?? [:]) }
        return services
    }
}
