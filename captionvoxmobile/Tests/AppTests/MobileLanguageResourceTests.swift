import XCTest
@testable import FielvioVox

final class MobileLanguageResourceTests: XCTestCase {
    func testBundledCapabilitiesReachExactlyThirtyTranslationDirectionsAndSevenOriginals() throws {
        let registry = try MobileResources.read("languages", as: LanguageRegistry.self)
        let catalog = try MobileResources.read("prompts", as: PromptCatalog.self)
        let codes = Set(registry.languages.map(\.code))
        XCTAssertEqual(codes, ["en", "pl", "de", "fr", "es", "it"])
        XCTAssertEqual(registry.translationAnchor, "en")
        XCTAssertEqual(catalog.specs.count, 134)
        var directions = Set<String>()
        for source in codes {
            for target in codes {
                for mode in [LiveMode.translatedCaptions, .lector] {
                    let selection = LiveSelection(mode: mode, source: source, target: target)
                    if source != target {
                        try selection.validate(codes: codes)
                        let spec = try catalog.spec(selection)
                        XCTAssertEqual(spec.sourceLanguage, source)
                        XCTAssertEqual(spec.targetLanguage, target)
                        XCTAssertEqual(spec.mode, mode.rawValue)
                        XCTAssertFalse(spec.prompt.isEmpty)
                        directions.insert("\(source)>\(target)")
                    } else {
                        XCTAssertThrowsError(try selection.validate(codes: codes))
                        XCTAssertThrowsError(try catalog.spec(selection))
                    }
                }
            }
        }
        XCTAssertEqual(directions, Set(codes.flatMap { source in codes.filter { $0 != source }.map { "\(source)>\($0)" } }))
        for source in codes.union(["auto"]) {
            let selection = LiveSelection(mode: .captions, source: source, target: nil)
            try selection.validate(codes: codes)
            let spec = try catalog.spec(selection)
            XCTAssertEqual(spec.sourceLanguage, source)
            XCTAssertNil(spec.targetLanguage)
        }
        for source in ["pt", "nl", "cs", "uk", "ro", "auto"] {
            for mode in [LiveMode.translatedCaptions, .lector] {
                for selection in [LiveSelection(mode: mode, source: source, target: "en"),
                                  LiveSelection(mode: mode, source: "en", target: source)] {
                    XCTAssertThrowsError(try selection.validate(codes: codes))
                    XCTAssertThrowsError(try catalog.spec(selection))
                }
            }
            if source != "auto" {
                let selection = LiveSelection(mode: .captions, source: source, target: nil)
                XCTAssertThrowsError(try selection.validate(codes: codes))
                XCTAssertThrowsError(try catalog.spec(selection))
            }
        }
    }

    func testBundleOffersOnlyTheMobileLocalizationsIncludingPrivacyDescriptions() throws {
        let expected: Set<String> = ["en", "pl", "de", "fr", "es", "it"]
        XCTAssertEqual(Set(Bundle.main.localizations).subtracting(["Base"]), expected)
        for code in expected {
            let path = try XCTUnwrap(Bundle.main.path(forResource: code, ofType: "lproj"))
            let bundle = try XCTUnwrap(Bundle(path: path))
            let description = bundle.localizedString(forKey: "NSScreenCaptureUsageDescription", value: nil, table: "InfoPlist")
            XCTAssertNotEqual(description, "NSScreenCaptureUsageDescription", code)
            XCTAssertFalse(description.isEmpty, code)
        }
    }
}
