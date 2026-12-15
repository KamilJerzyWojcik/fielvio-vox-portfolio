import Foundation
import XCTest
@testable import FielvioVox

final class MobileLocalizationResourceTests: XCTestCase {
    func testBuiltBundleIncludesPrivacyReasonsAndUnlimitedProductIdentity() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        let apis = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let names = Set(apis.compactMap { $0["NSPrivacyAccessedAPIType"] as? String })
        XCTAssertTrue(names.contains("NSPrivacyAccessedAPICategoryUserDefaults"))
        XCTAssertTrue(names.contains("NSPrivacyAccessedAPICategorySystemBootTime"))
        XCTAssertTrue(names.contains("NSPrivacyAccessedAPICategoryFileTimestamp"))
        for api in apis { XCTAssertFalse((api["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? []).isEmpty) }
        XCTAssertEqual(Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String, "FielvioVox")
        XCTAssertEqual(Bundle.main.infoDictionary?["CaptionVoxEdition"] as? String, "full")
    }
    func testBaseInfoPlistContainsTheGeneratedCaptureDescription() throws {
        // Read the base plist directly: object(forInfoDictionaryKey:) can mask
        // a missing required key by consulting localized InfoPlist.strings.
        let description = try XCTUnwrap(Bundle.main.infoDictionary?["NSScreenCaptureUsageDescription"] as? String)
        XCTAssertEqual(description, MobileLocalization.text(.captureExplanation, locale: Locale(identifier: "en")))
        XCTAssertFalse(description.contains("$("), "Build-setting placeholders must be expanded in the installed bundle")
    }

    func testEveryTypedKeyResolvesFromEveryRealBundledLanguage() {
        XCTAssertEqual(MobileStringKey.supportedLanguageCodes, ["en", "pl", "de", "fr", "es", "it"])
        for language in MobileStringKey.supportedLanguageCodes {
            for key in MobileStringKey.allCases {
                let result = MobileLocalization.text(key, locale: Locale(identifier: language))
                XCTAssertNotEqual(result, key.rawValue, "\(language)/\(key.rawValue)")
                XCTAssertFalse(result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(language)/\(key.rawValue)")
            }
        }
    }

    func testExplicitLocaleChangesRealBundleCopyWithinOneProcess() {
        let expected = [
            "en": "Choose a mode", "pl": "Wybierz tryb",
            "de": "Wähle einen Modus", "fr": "Choisissez un mode",
            "es": "Elige un modo", "it": "Scegli una modalità",
        ]
        for language in ["en", "pl", "de", "fr", "es", "it", "pl", "en"] {
            XCTAssertEqual(MobileLocalization.text(.helpChooseTitle, locale: Locale(identifier: language)), expected[language])
        }
        XCTAssertEqual(MobileLocalization.text(.helpChooseTitle, locale: Locale(identifier: "es_MX")), expected["es"])
        XCTAssertEqual(MobileLocalization.remaining(65, locale: Locale(identifier: "en")), "Remaining today: 01:05")
        XCTAssertEqual(MobileLocalization.remaining(65, locale: Locale(identifier: "pl")), "Pozostało dziś: 01:05")
    }
}
