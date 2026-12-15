import XCTest
@testable import FielvioVox

@MainActor
final class MobileSettingsIntegrationTests: XCTestCase {
    private let codes: Set<String> = ["en", "pl", "de", "fr", "es", "it"]

    func testStoredLanguageMigrationPreservesOtherChoicesAndSurvivesReload() {
        let cases: [(LiveMode, String, String, String, String)] = [
            (.translatedCaptions, "en", "sv", "en", "pl"),
            (.lector, "sv", "en", "pl", "en"),
            (.captions, "sv", "sv", "auto", "pl")
        ]
        for (mode, source, target, expectedSource, expectedTarget) in cases {
            let suite = "cvx-settings-migration-\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suite)!
            defer { defaults.removePersistentDomain(forName: suite) }
            let store = MobilePreferenceStore(defaults: defaults)
            var saved = MobilePreferences()
            saved.mode = mode; saved.source = source; saved.target = target
            saved.voice = "cove"; saved.captionFontSize = 32
            saved.captionBackgroundOpacity = 0.5; saved.lectorVolume = 0.35
            store.save(saved)
            defaults.set("preserved", forKey: "unrelated-setting")

            let settings = MobileSettings(store: store, codes: codes, anchor: "en")
            var expected = saved
            expected.source = expectedSource; expected.target = expectedTarget
            XCTAssertEqual(settings.snapshot, expected)
            let reopened = MobilePreferenceStore(defaults: UserDefaults(suiteName: suite)!)
            XCTAssertEqual(reopened.load(), expected)
            XCTAssertEqual(MobileSettings(store: reopened, codes: codes, anchor: "en").snapshot, expected)
            XCTAssertEqual(defaults.string(forKey: "unrelated-setting"), "preserved")
        }
    }

    func testSelectionAndAppearancePersistBeforeFacadeReceivesTheSnapshot() {
        let suite = "cvx-settings-selection-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MobilePreferenceStore(defaults: defaults)
        let settings = MobileSettings(store: store, codes: codes, anchor: "en")
        var published: [MobilePreferences] = []
        settings.onChange = { snapshot in
            XCTAssertEqual(store.load(), snapshot)
            published.append(snapshot)
        }
        settings.selectSource("de")
        settings.selectTarget("it")
        settings.swapLanguages()
        settings.selectMode(.captions)
        settings.selectSource("auto")
        settings.selectMode(.translatedCaptions)
        settings.selectVoice("cove", allowedVoices: ["sol", "cove"])
        settings.setCaptionFontSize(80)
        settings.setCaptionBackgroundOpacity(-0.5)
        settings.setLectorVolume(0.35)

        let saved = settings.snapshot
        XCTAssertEqual(saved.mode, .translatedCaptions)
        XCTAssertEqual(saved.source, "en")
        XCTAssertEqual(saved.target, "de")
        XCTAssertEqual(saved.voice, "cove")
        XCTAssertEqual(saved.captionFontSize, 44)
        XCTAssertEqual(saved.captionBackgroundOpacity, 0.2)
        XCTAssertEqual(saved.lectorVolume, 0.35)
        XCTAssertEqual(published.last, saved)
        XCTAssertEqual(MobileSettings(store: MobilePreferenceStore(defaults: UserDefaults(suiteName: suite)!),
                                      codes: codes, anchor: "en").snapshot, saved)

        settings.selectSource("sv")
        settings.selectTarget("en")
        settings.selectVoice("unknown", allowedVoices: ["sol", "cove"])
        settings.setCaptionFontSize(.nan)
        settings.setCaptionBackgroundOpacity(.infinity)
        settings.setLectorVolume(-.infinity)
        XCTAssertEqual(settings.snapshot, saved)
        XCTAssertEqual(store.load(), saved)
    }
}
