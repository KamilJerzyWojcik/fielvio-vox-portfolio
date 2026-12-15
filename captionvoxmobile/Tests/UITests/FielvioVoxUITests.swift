import XCTest
import UIKit

final class FielvioVoxUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false; XCUIDevice.shared.orientation = .portrait }
    override func tearDown() {
        if let app {
            if app.state != .notRunning {
                let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); picture.lifetime = .keepAlways; add(picture)
                if (testRun?.failureCount ?? 0) > 0 { add(XCTAttachment(string: app.debugDescription)) }
            }
            app.terminate()
        }
        XCUIDevice.shared.orientation = .portrait
    }
    private func launch(_ arguments: [String] = []) {
        app = XCUIApplication(bundleIdentifier: "pl.fielvio.captionvoxmobile.uihost")
        app.launchArguments = ["-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"] + arguments
        app.launch()
    }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func visible(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let item = element(id)
        XCTAssertTrue(item.exists || item.waitForExistence(timeout: 5), id, file: file, line: line)
        let fixture = element("fixtureBounds")
        func contentFrame() -> CGRect { fixture.exists ? fixture.frame : app.frame }
        if !UITestGeometry.contains(item.frame, in: contentFrame()) || !item.isHittable {
            let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                item.exists && UITestGeometry.contains(item.frame, in: contentFrame()) && item.isHittable
            }, object: item)
            XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed,
                "Did not become fully visible after transition: \(id). \(geometryDiagnostic(item, viewport: contentFrame()))", file: file, line: line)
        }
        XCTAssertTrue(item.isHittable, "Unreachable: \(id)", file: file, line: line)
        XCTAssertTrue(UITestGeometry.contains(item.frame, in: contentFrame()), "Clipped: \(id) \(item.frame)", file: file, line: line)
    }
    private func geometryDiagnostic(_ item: XCUIElement, viewport: CGRect) -> String {
        func dimensions(_ rect: CGRect) -> String {
            [rect.minX, rect.minY, rect.maxX, rect.maxY, rect.width, rect.height]
                .map { String(format: "%.17g", Double($0)) }.joined(separator: ",")
        }
        return "viewport=\(dimensions(viewport)); item=\(dimensions(item.frame)); hittable=\(item.isHittable); contained=\(viewport.contains(item.frame))"
    }
    private func scrollToChoice(_ id: String, up: Bool = true, listID: String = "languageChoiceList") {
        let list = element(listID)
        for _ in 0..<12 {
            let choice = element("choice.\(id)")
            if choice.isHittable && list.frame.contains(choice.frame) { return }
            if up { list.swipeUp() } else { list.swipeDown() }
        }
    }
    private func openVoiceList() {
        element("optionsButton").tap()
        for _ in 0..<5 {
            if element("lectorSettingsButton").isHittable { break }
            element("nextPageButton").tap()
        }
        element("lectorSettingsButton").tap(); element("voicePicker").tap()
    }
    private func openOption(_ id: String) {
        if !element(id).exists || !element(id).isHittable {
            for _ in 0..<8 {
                if !element("previousPageButton").exists || !element("previousPageButton").isEnabled { break }
                element("previousPageButton").tap()
            }
        }
        for _ in 0..<8 {
            if element(id).exists && element(id).isHittable { break }
            element("nextPageButton").tap()
        }
        visible(id); element(id).tap()
    }
    private func waitForLabel(_ id: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.element(id).exists && self.element(id).label == expected
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed,
            "Expected final content after transition: \(expected)", file: file, line: line)
    }
    func testExplicitAudioConsentInEveryLanguageAndOrientation() {
        let cases = [
            ("en", "Send audio to OpenAI?", "Allow and continue", "Cancel"),
            ("pl", "Przesyłać audio do OpenAI?", "Zezwól i kontynuuj", "Anuluj"),
            ("de", "Audio an OpenAI senden?", "Erlauben und fortfahren", "Abbrechen"),
            ("fr", "Envoyer l’audio à OpenAI ?", "Autoriser et continuer", "Annuler"),
            ("es", "¿Enviar audio a OpenAI?", "Permitir y continuar", "Cancelar"),
            ("it", "Inviare l’audio a OpenAI?", "Consenti e continua", "Annulla")
        ]
        for (language, title, allow, cancel) in cases {
            for large in [false, true] {
                launch(["--fixture-language", language, "--fixture-no-audio-consent"] + (large ? ["--fixture-large"] : []))
                for orientation: UIDeviceOrientation in [.portrait, .landscapeLeft] {
                    rotateAndWaitForLayout(orientation, elementIDs: ["startButton"])
                    visible("startButton")
                    element("startButton").tap()
                    XCTAssertTrue(app.alerts.staticTexts[title].waitForExistence(timeout: 4))
                    XCTAssertTrue(app.alerts.buttons[allow].isHittable)
                    XCTAssertTrue(app.alerts.buttons[cancel].isHittable)
                    app.alerts.buttons[cancel].tap()
                    XCTAssertFalse(element("stopButton").exists)
                }
                visible("startButton"); element("startButton").tap()
                app.alerts.buttons[allow].tap()
                XCTAssertTrue(element("stopButton").waitForExistence(timeout: 4))
                capture("audio-consent-\(language)-\(large)")
                app.terminate()
            }
        }
    }

    func testCaptureLocalizedStoreScreens() {
        for language in ["en", "pl", "de", "fr", "es", "it"] {
            XCUIDevice.shared.orientation = .portrait
            launch(["--fixture-language", language, "--fixture-store"])
            capture("store-\(language)-01-home")
            element("optionsButton").tap()
            capture("store-\(language)-02-options")
            openOption("captionSettingsButton")
            rotateAndWaitForLayout(.landscapeLeft, elementIDs: ["captionPreview"])
            capture("store-\(language)-03-captions-landscape")
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
            launch(["--fixture-language", language, "--fixture-lector", "--fixture-store"])
            capture("store-\(language)-04-voice")
            app.terminate()
        }
    }
    func testProductPrivacyWebsiteOpensTheSelectedLanguage() {
        launch()
        element("optionsButton").tap()
        openOption("privacyPolicyButton")
        for _ in 0..<20 {
            if element("privacyWebsiteLink").isHittable { break }
            element("privacyPolicyDocument").swipeUp()
        }
        element("privacyWebsiteLink").tap()
        XCTAssertTrue(app.alerts.staticTexts["https://fielviovox.fielvio.pl/pl/privacy/"].waitForExistence(timeout: 5))
    }

    func testPrivacyPolicyAndUserGuideAreSeparateDestinations() {
        launch()
        element("optionsButton").tap()
        XCTAssertFalse(element("helpPrivacyButton").exists)
        visible("privacyPolicyButton"); visible("userGuideButton")
        XCTAssertEqual(element("privacyPolicyButton").label, "Polityka prywatności")
        XCTAssertEqual(element("userGuideButton").label, "Instrukcja obsługi")
        capture("options-privacy-and-guide")
        openOption("privacyPolicyButton")
        visible("privacyPolicyDocument")
        XCTAssertTrue(app.navigationBars["Polityka prywatności"].exists)
        XCTAssertFalse(element("helpPager").exists)
        capture("privacy-document")
        for _ in 0..<20 {
            if element("privacyContactLink").isHittable { break }
            element("privacyPolicyDocument").swipeUp()
        }
        visible("privacyContactLink"); visible("privacyOpenAILink")
        capture("privacy-contact")
        element("privacyContactLink").tap()
        XCTAssertTrue(app.alerts.staticTexts["mailto:kamil.wojcik@fielvio.pl"].exists)
        app.alerts.buttons["OK"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        openOption("userGuideButton")
        visible("helpPager")
        XCTAssertTrue(app.navigationBars["Instrukcja obsługi"].exists)
        XCTAssertEqual(element("pageIndicator").label, "Strona 1 z 5")
    }
    func testPrivacyAndGuideFitAllLanguagesTextSizesAndOrientations() {
        let cases = [
            ("en", "Privacy policy", "User guide", "This policy describes FielvioVox on iPhone.", "Choose a mode"),
            ("pl", "Polityka prywatności", "Instrukcja obsługi", "Ta polityka opisuje FielvioVox na iPhonie.", "Wybierz tryb"),
            ("de", "Datenschutzerklärung", "Bedienungsanleitung", "Diese Erklärung beschreibt FielvioVox auf dem iPhone.", "Wähle einen Modus"),
            ("fr", "Politique de confidentialité", "Mode d’emploi", "Cette politique décrit FielvioVox sur iPhone.", "Choisissez un mode"),
            ("es", "Política de privacidad", "Guía de uso", "Esta política describe FielvioVox en el iPhone.", "Elige un modo"),
            ("it", "Informativa sulla privacy", "Guida all’uso", "Questa informativa descrive FielvioVox su iPhone.", "Scegli una modalità")
        ]
        for (language, policy, guide, introduction, firstTitle) in cases {
            for large in [false, true] {
                launch(["--fixture-small", "--fixture-language", language]
                       + (large ? ["--fixture-large", "--fixture-dark"] : []))
                element("optionsButton").tap()
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    rotateAndWaitForLayout(orientation, elementIDs: ["signOutButton"])
                    visible("signOutButton")
                    openOption("privacyPolicyButton")
                    visible("privacyPolicyDocument")
                    XCTAssertTrue(app.navigationBars[policy].exists)
                    XCTAssertTrue(element("privacyIntroduction").label.hasPrefix(introduction))
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                    openOption("userGuideButton")
                    visible("helpPager"); visible("helpCardTitle")
                    XCTAssertTrue(app.navigationBars[guide].exists)
                    XCTAssertEqual(element("helpCardTitle").label, firstTitle)
                    let initialTitleFrame = element("helpCardTitle").frame
                    if element("helpCardBody").exists { visible("helpCardBody") }
                    visible("nextPageButton"); visible("previousPageButton")
                    let initial = element("pageIndicator").label
                    element("nextPageButton").tap()
                    XCTAssertNotEqual(element("pageIndicator").label, initial)
                    element("previousPageButton").tap()
                    XCTAssertEqual(element("pageIndicator").label, initial)
                    let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                        self.element("helpCardTitle").label == firstTitle
                            && abs(self.element("helpCardTitle").frame.minX - initialTitleFrame.minX) < 1
                    }, object: nil)
                    XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed)
                    if language == "pl", !large { capture("guide-split-\(orientation == .portrait ? "portrait" : "landscape")") }
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                }
                app.terminate()
            }
        }
    }
    func testGuideWorksWithReducedMotion() {
        launch(["--fixture-reduce-motion"])
        element("optionsButton").tap(); openOption("userGuideButton")
        element("nextPageButton").tap()
        XCTAssertEqual(element("pageIndicator").label, "Strona 2 z 5")
        element("helpPager").swipeLeft()
        XCTAssertEqual(element("pageIndicator").label, "Strona 3 z 5")
        element("previousPageButton").tap()
        XCTAssertEqual(element("pageIndicator").label, "Strona 2 z 5")
    }
    func testGuideKeepsCurrentTopicAcrossRotation() {
        launch()
        element("optionsButton").tap(); openOption("userGuideButton")
        for _ in 0..<3 { element("nextPageButton").tap() }
        waitForLabel("helpCardTitle", "Słuchaj tłumaczenia")
        let title = element("helpCardTitle").label
        XCTAssertEqual(title, "Słuchaj tłumaczenia")
        rotateAndWaitForLayout(.landscapeLeft, elementIDs: ["helpPager", "nextPageButton"])
        waitForLabel("helpCardTitle", title)
        visible("helpCardTitle")
        XCTAssertEqual(element("helpCardTitle").label, title)
        capture("guide-current-topic-landscape")
        rotateAndWaitForLayout(.portrait, elementIDs: ["helpPager", "nextPageButton"])
        XCTAssertEqual(element("helpCardTitle").label, title)
        element("helpPager").swipeRight()
        waitForLabel("helpCardTitle", "Czytaj wygodnie")
        XCTAssertEqual(element("helpCardTitle").label, "Czytaj wygodnie")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        visible("userGuideButton"); visible("privacyPolicyButton")
    }
    func testSmallLandscapeGuideKeepsTheLastWordVisibleAfterPaging() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(["--fixture-small"])
        element("optionsButton").tap(); openOption("userGuideButton")
        visible("helpCardBody")
        let initial = element("helpCardBody").frame
        element("nextPageButton").tap(); element("previousPageButton").tap()
        waitForLabel("helpCardTitle", "Wybierz tryb")
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            abs(self.element("helpCardBody").frame.minX - initial.minX) < 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed)
        let paragraph = element("helpCardBody")
        XCTAssertTrue(paragraph.label.hasSuffix("językami."))
        let required = (paragraph.label as NSString).boundingRect(
            with: CGSize(width: paragraph.frame.width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: UIFont.systemFont(ofSize: 17)], context: nil)
        XCTAssertGreaterThanOrEqual(paragraph.frame.height + 0.5, ceil(required.height))
        capture("guide-small-landscape-complete-paragraph")
    }
    func testLandscapeModeListShowsAllModesAndRemembersSelection() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(["--fixture-small"])
        element("liveModePicker").tap()
        XCTAssertEqual(app.scrollViews.count, 1, "All three modes belong to one scrollable list")
        visible("modeChoiceList")
        for mode in ["captions", "translated_captions", "lector"] { visible("choice.\(mode)") }
        XCTAssertTrue(element("choice.translated_captions").isSelected)
        XCTAssertFalse(element("pageIndicator").exists)
        XCTAssertFalse(element("previousPageButton").exists)
        XCTAssertFalse(element("nextPageButton").exists)
        for mode in ["lector", "captions", "translated_captions"] {
            element("choice.\(mode)").tap()
            visible("liveModePicker")
            element("liveModePicker").tap()
            for option in ["captions", "translated_captions", "lector"] {
                visible("choice.\(option)")
                XCTAssertEqual(element("choice.\(option)").isSelected, option == mode)
            }
        }
        capture("mode-list-polish-landscape")
    }
    func testModeListFitsEveryLanguageTextSizeAndOrientation() {
        let cases = [
            ("en", "Mode", ["Original captions", "Translated captions", "Spoken translation"]),
            ("pl", "Tryb", ["Napisy w oryginale", "Tłumaczone napisy", "Lektor"]),
            ("de", "Modus", ["Originaluntertitel", "Übersetzte Untertitel", "Sprachausgabe"]),
            ("fr", "Mode", ["Sous-titres originaux", "Sous-titres traduits", "Traduction vocale"]),
            ("es", "Modo", ["Subtítulos originales", "Subtítulos traducidos", "Traducción en voz alta"]),
            ("it", "Modalità", ["Sottotitoli originali", "Sottotitoli tradotti", "Traduzione vocale"])
        ]
        let modes = ["captions", "translated_captions", "lector"]
        for (language, title, labels) in cases {
            for large in [false, true] {
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    XCUIDevice.shared.orientation = orientation
                    launch(["--fixture-small", "--fixture-language", language]
                           + (large ? ["--fixture-large", "--fixture-dark"] : []))
                    element("liveModePicker").tap()
                    visible("modeChoiceList"); visible("choice.translated_captions")
                    XCTAssertTrue(app.navigationBars[title].exists)
                    XCTAssertFalse(element("pageIndicator").exists)
                    XCTAssertFalse(element("nextPageButton").exists)
                    XCTAssertFalse(element("previousPageButton").exists)
                    XCTAssertEqual(app.scrollViews.count, 1)
                    for (index, mode) in modes.enumerated() {
                        if large { scrollToChoice(mode, up: index > 0, listID: "modeChoiceList") }
                        visible("choice.\(mode)")
                        XCTAssertEqual(element("choice.\(mode)").label, labels[index])
                        XCTAssertEqual(element("choice.\(mode)").isSelected, index == 1)
                        assertMinimumHitHeight(element("choice.\(mode)"))
                    }
                    app.terminate()
                }
            }
        }
    }
    func testVoiceChoicesUseOneScrollablePageAndRememberSelection() {
        launch(["--fixture-small"])
        openVoiceList()
        visible("voiceChoiceList"); visible("choice.sol")
        XCTAssertTrue(element("choice.sol").isSelected)
        XCTAssertFalse(element("pageIndicator").exists)
        XCTAssertFalse(element("nextPageButton").exists)
        XCTAssertFalse(element("previousPageButton").exists)
        XCTAssertEqual(app.scrollViews.count, 1)
        scrollToChoice("juniper", up: false, listID: "voiceChoiceList")
        visible("choice.juniper"); element("choice.juniper").tap()
        XCTAssertTrue(element("voicePicker").label.contains("Juniper"))
        element("voicePicker").tap()
        visible("choice.juniper"); XCTAssertTrue(element("choice.juniper").isSelected)
        scrollToChoice("cove", listID: "voiceChoiceList")
        visible("choice.cove"); element("choice.cove").tap()
        XCTAssertTrue(element("voicePicker").label.contains("Cove"))
        element("voicePicker").tap()
        visible("choice.cove"); XCTAssertTrue(element("choice.cove").isSelected)
        element("voiceChoiceList").swipeLeft()
        visible("voiceChoiceList")
        XCTAssertFalse(element("pageIndicator").exists)
        XCTAssertTrue(element("choice.cove").isSelected)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        visible("voicePicker")
    }
    func testVoiceListFitsEveryLanguageTextSizeAndOrientation() {
        let titles = [("en", "Voice"), ("pl", "Głos"), ("de", "Stimme"),
                      ("fr", "Voix"), ("es", "Voz"), ("it", "Voce")]
        for (language, title) in titles {
            for large in [false, true] {
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    XCUIDevice.shared.orientation = orientation
                    launch(["--fixture-small", "--fixture-language", language]
                           + (large ? ["--fixture-large", "--fixture-dark"] : []))
                    openVoiceList()
                    visible("voiceChoiceList"); visible("choice.sol")
                    XCTAssertTrue(app.navigationBars[title].exists)
                    XCTAssertEqual(element("choice.sol").label, "Sol")
                    XCTAssertTrue(element("choice.sol").isSelected)
                    assertMinimumHitHeight(element("choice.sol"))
                    XCTAssertFalse(element("pageIndicator").exists)
                    XCTAssertFalse(element("nextPageButton").exists)
                    XCTAssertFalse(element("previousPageButton").exists)
                    XCTAssertEqual(app.scrollViews.count, 1)
                    if language == "pl", large, orientation == .landscapeLeft {
                        capture("voice-list-polish-largest-landscape")
                    }
                    app.terminate()
                }
            }
        }
    }
    private func rotateAndWaitForLayout(_ orientation: UIDeviceOrientation,
                                      elementIDs: [String] = ["liveStatus", "startButton", "stopButton"]) {
        XCUIDevice.shared.orientation = orientation
        var previousFrames: [CGRect] = []
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let fixture = self.element("fixtureBounds")
            let frames = [self.app.frame, fixture.exists ? fixture.frame : self.app.frame]
                + elementIDs.map { self.element($0).frame }
            defer { previousFrames = frames }
            return frames == previousFrames && frames.allSatisfy { !$0.isEmpty }
                && (frames[0].width > frames[0].height) == (orientation == .landscapeLeft)
                && (frames[1].width > frames[1].height) == (orientation == .landscapeLeft)
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 8), .completed,
                       "Layout did not settle after rotation")
    }
    func testAudioRoutePauseNoticeFitsAllLanguagesAndOrientations() {
        let cases = [
            ("en", "Audio device disconnected. Tap Resume.", "Resume", "Stop"),
            ("pl", "Odłączono urządzenie audio. Wybierz Wznów.", "Wznów", "Zatrzymaj"),
            ("de", "Audiogerät getrennt. Wähle Fortsetzen.", "Fortsetzen", "Stoppen"),
            ("fr", "Appareil audio déconnecté. Touchez Reprendre.", "Reprendre", "Arrêter"),
            ("es", "Dispositivo de audio desconectado. Pulsa Reanudar.", "Reanudar", "Detener"),
            ("it", "Dispositivo audio scollegato. Tocca Riprendi.", "Riprendi", "Interrompi")
        ]
        for (language, notice, resume, stop) in cases {
            for large in [false, true] {
                launch(["--fixture-small", "--fixture-language", language,
                        "--fixture-lector", "--fixture-route-paused"]
                       + (large ? ["--fixture-large", "--fixture-dark"] : []))
                for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                    rotateAndWaitForLayout(orientation)
                    for id in ["liveStatus", "startButton", "stopButton", "liveModePicker", "optionsButton"] { visible(id) }
                    XCTAssertEqual(element("liveStatus").label, notice)
                    XCTAssertEqual(element("startButton").label, resume)
                    XCTAssertEqual(element("stopButton").label, stop)
                    XCTAssertFalse(element("liveModePicker").isEnabled)
                    XCTAssertGreaterThanOrEqual(element("liveStatus").frame.minY, element("liveModePicker").frame.maxY)
                    XCTAssertFalse(element("captionsPanel").exists)
                    XCTAssertEqual(app.scrollViews.count, 0)
                }
                if language == "pl" { capture(large ? "audio-route-pause-large" : "audio-route-pause") }
                element("stopButton").tap()
                XCTAssertTrue(element("liveModePicker").isEnabled)
                XCTAssertFalse(element("stopButton").exists)
                app.terminate()
            }
        }
    }

    func testCapturePauseNoticeAndManualActionsFitEveryLanguageAndOrientation() {
        let modeLabels = [
            "en": ["Translated captions", "Spoken translation"], "pl": ["Tłumaczone napisy", "Lektor"],
            "de": ["Übersetzte Untertitel", "Sprachausgabe"], "fr": ["Sous-titres traduits", "Traduction vocale"],
            "es": ["Subtítulos traducidos", "Traducción en voz alta"], "it": ["Sottotitoli tradotti", "Traduzione vocale"]
        ]
        let cases = [
            ("en", "Locking the screen pauses listening. Tap Resume.", "Resume", "Stop"),
            ("pl", "Blokada ekranu przerywa słuchanie. Wybierz Wznów.", "Wznów", "Zatrzymaj"),
            ("de", "Die Bildschirmsperre pausiert Audio. Wähle Fortsetzen.", "Fortsetzen", "Stoppen"),
            ("fr", "Le verrouillage met l’écoute en pause. Touchez Reprendre.", "Reprendre", "Arrêter"),
            ("es", "Bloquear la pantalla pausa la escucha. Pulsa Reanudar.", "Reanudar", "Detener"),
            ("it", "Il blocco schermo sospende l’ascolto. Tocca Riprendi.", "Riprendi", "Interrompi")
        ]
        for (language, notice, resume, stop) in cases {
            for large in [false, true] {
                for lector in [false, true] {
                    launch(["--fixture-small", "--fixture-language", language, "--fixture-capture-paused"]
                           + (lector ? ["--fixture-lector"] : []) + (large ? ["--fixture-large", "--fixture-dark"] : []))
                    for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                        rotateAndWaitForLayout(orientation)
                        visible("liveStatus"); visible("startButton"); visible("stopButton"); visible("optionsButton")
                        let bounds = element("fixtureBounds").frame
                        XCTAssertEqual(bounds.width > bounds.height, orientation == .landscapeLeft)
                        XCTAssertEqual(element("liveStatus").label, notice)
                        XCTAssertEqual(element("startButton").label, resume)
                        XCTAssertEqual(element("stopButton").label, stop)
                        visible("liveModePicker")
                        XCTAssertFalse(element("liveModePicker").isEnabled)
                        XCTAssertEqual(element("liveModePicker").label, modeLabels[language]?[lector ? 1 : 0])
                        if element("languageSettingsButton").exists {
                            visible("languageSettingsButton")
                            XCTAssertFalse(element("languageSettingsButton").isEnabled)
                        } else {
                            visible("sourceLanguagePicker"); visible("targetLanguagePicker")
                            XCTAssertFalse(element("sourceLanguagePicker").isEnabled)
                            XCTAssertFalse(element("targetLanguagePicker").isEnabled)
                        }
                        XCTAssertGreaterThanOrEqual(element("liveStatus").frame.minY,
                                                    element("liveModePicker").frame.maxY)
                        XCTAssertFalse(element("captionsPanel").exists)
                        XCTAssertEqual(app.scrollViews.count, 0)
                    }
                    if language == "pl", lector {
                        capture(large ? "pause-header-polish-largest-landscape" : "pause-header-polish-landscape")
                    }
                    element("stopButton").tap()
                    XCTAssertFalse(element("stopButton").exists)
                    XCTAssertTrue(element("liveModePicker").isEnabled)
                    app.terminate()
                }
            }
        }
    }
    func testLiteCapturePauseKeepsBannerConfigurationAndActionsVisible() {
        for language in ["en", "pl", "de", "fr", "es", "it"] {
            launch(["--fixture-small", "--fixture-language", language, "--fixture-capture-paused",
                    "--fixture-lector", "--fixture-lite", "--fixture-large", "--fixture-dark"])
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                rotateAndWaitForLayout(orientation)
                for id in ["liteBanner", "liveModePicker", "languageSettingsButton", "liveStatus", "startButton", "stopButton"] {
                    visible(id)
                }
                XCTAssertFalse(element("liveModePicker").isEnabled)
                XCTAssertFalse(element("languageSettingsButton").isEnabled)
                XCTAssertEqual(app.scrollViews.count, 0)
            }
            app.terminate()
        }
    }
    func testLanguageChoicesUseOneScrollablePageAndRememberSelection() {
        launch(["--fixture-small"])
        element("liveModePicker").tap()
        visible("choice.translated_captions"); element("choice.translated_captions").tap()
        element("targetLanguagePicker").tap()
        visible("languageChoiceList")
        XCTAssertFalse(element("nextPageButton").exists)
        XCTAssertFalse(element("previousPageButton").exists)
        assertRemovedLanguageChoicesAreAbsent()
        scrollToChoice("it")
        visible("choice.it"); element("choice.it").tap()
        XCTAssertTrue(element("targetLanguagePicker").label.contains("Italiano"))
        element("targetLanguagePicker").tap()
        visible("choice.it")
        XCTAssertTrue(element("choice.it").isSelected)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        element("sourceLanguagePicker").tap()
        visible("languageChoiceList")
        assertRemovedLanguageChoicesAreAbsent()
        scrollToChoice("fr")
        visible("choice.fr"); element("choice.fr").tap()
        XCTAssertTrue(element("targetLanguagePicker").label.contains("Italiano"))
        element("optionsButton").tap()
        element("uiLanguageButton").tap()
        visible("languageChoiceList")
        assertRemovedLanguageChoicesAreAbsent()
        scrollToChoice("it"); element("choice.it").tap()
        element("uiLanguageButton").tap()
        visible("choice.it"); XCTAssertTrue(element("choice.it").isSelected)
        XCTAssertFalse(element("nextPageButton").exists)
    }
    func testHelpCardsSupportSwipingAndArrowNavigation() {
        launch()
        element("optionsButton").tap(); element("userGuideButton").tap()
        visible("helpPager")
        visible("helpCardTitle"); visible("helpCardBody")
        XCTAssertEqual(element("pageIndicator").label, "Strona 1 z 5")
        let firstTitle = element("helpCardTitle").label
        capture("help-choose-illustration")
        element("helpPager").swipeUp()
        XCTAssertEqual(element("pageIndicator").label, "Strona 1 z 5", "Vertical movement must not change pages")
        element("helpPager").swipeRight()
        XCTAssertEqual(element("pageIndicator").label, "Strona 1 z 5")
        element("helpPager").swipeLeft()
        XCTAssertEqual(element("pageIndicator").label, "Strona 2 z 5")
        XCTAssertNotEqual(element("helpCardTitle").label, firstTitle)
        element("helpPager").swipeRight()
        XCTAssertEqual(element("pageIndicator").label, "Strona 1 z 5")
        element("nextPageButton").tap()
        XCTAssertEqual(element("pageIndicator").label, "Strona 2 z 5")
        for _ in 0..<3 { element("helpPager").swipeLeft() }
        XCTAssertEqual(element("pageIndicator").label, "Strona 5 z 5")
        XCTAssertFalse(element("nextPageButton").isEnabled)
        XCTAssertTrue(element("instructionPages").exists)
        capture("help-privacy-card")
    }
    func testCompactOptionsSupportHorizontalSwipesWithoutActivatingRows() {
        launch(["--fixture-small", "--fixture-large"])
        element("optionsButton").tap()
        visible("pageIndicator")
        let initial = element("pageIndicator").label
        for _ in 0..<5 {
            app.swipeLeft()
            visible("pageIndicator")
            XCTAssertNotEqual(element("pageIndicator").label, initial)
            XCTAssertTrue(element("signOutButton").exists)
            app.swipeRight()
            visible("pageIndicator")
            XCTAssertEqual(element("pageIndicator").label, initial)
        }
        app.swipeRight()
        visible("pageIndicator")
        XCTAssertEqual(element("pageIndicator").label, initial, "The first page must not pop the navigation stack")
    }
    func testHelpKeepsAllInstructionsReachableAtLargestTextInBothOrientations() {
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            launch(["--fixture-large", "--fixture-small"])
            let wide = orientation == .landscapeLeft
            XCTAssertTrue(NSPredicate { _, _ in wide ? self.app.frame.width > self.app.frame.height : self.app.frame.height > self.app.frame.width }
                .evaluate(with: app))
            visible("optionsButton"); element("optionsButton").tap()
            for _ in 0..<5 {
                if element("userGuideButton").isHittable { break }
                element("nextPageButton").tap()
            }
            visible("userGuideButton"); element("userGuideButton").tap()
            visible("helpPager")
            var content = ""
            var headings = Set<String>()
            for _ in 0..<60 {
                if element("helpCardTitle").exists {
                    visible("helpCardTitle")
                    let title = element("helpCardTitle").label
                    XCTAssertTrue(headings.insert(title).inserted, "Continuation must make space for instructions instead of repeating its heading: \(title)")
                    content += title + " "
                }
                if element("helpCardBody").exists { visible("helpCardBody"); content += element("helpCardBody").label + " " }
                visible("nextPageButton"); visible("previousPageButton")
                XCTAssertTrue(element("instructionPages").exists)
                if !element("nextPageButton").isEnabled { break }
                let previousPage = element("pageIndicator").label
                element("helpPager").swipeLeft()
                XCTAssertNotEqual(element("pageIndicator").label, previousPage, "Each swipe must advance the guide")
            }
            XCTAssertFalse(element("nextPageButton").isEnabled)
            for phrase in ["języki", "tle", "wiersze", "głośność", "OpenAI", "mikrofon", "chronione"] {
                XCTAssertTrue(content.contains(phrase), "Missing help content: \(phrase)")
            }
            capture("help-largest-text-\(wide ? "landscape" : "portrait")")
            app.terminate()
        }
    }
    func testLanguageListSupportsAutomaticSourceAtLargestTextAndDoesNotSwipePages() {
        launch(["--fixture-large", "--fixture-small"])
        element("liveModePicker").tap()
        scrollToChoice("captions", up: false, listID: "modeChoiceList")
        visible("choice.captions"); element("choice.captions").tap()
        element("languageSettingsButton").tap(); element("sourceLanguagePicker").tap()
        visible("languageChoiceList")
        scrollToChoice("auto", up: false)
        visible("choice.auto"); element("choice.auto").tap()
        XCTAssertTrue(element("sourceLanguagePicker").label.contains("Automatycznie"))
        element("sourceLanguagePicker").tap()
        scrollToChoice("it")
        visible("choice.it"); element("choice.it").tap()
        element("sourceLanguagePicker").tap()
        visible("choice.it")
        element("languageChoiceList").swipeLeft()
        XCTAssertFalse(element("pageIndicator").exists)
        XCTAssertTrue(element("choice.it").isSelected)
    }
    func testLitePagesShareSwipesAndPreserveBackNavigation() {
        launch(["--fixture-large", "--fixture-lite", "--fixture-small"])
        visible("liteBanner"); element("liteBanner").tap()
        visible("pageIndicator")
        let firstInfo = element("pageIndicator").label
        app.swipeLeft()
        XCTAssertNotEqual(element("pageIndicator").label, firstInfo)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        visible("liteBanner")
        app.terminate()
        launch()
        element("optionsButton").tap(); element("userGuideButton").tap()
        element("helpPager").swipeLeft()
        // A fixed edge distance keeps the native back gesture inside the edge on wider screens.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.4)).withOffset(CGVector(dx: 1, dy: 0))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.4)))
        visible("userGuideButton")
    }
    func testSinglePageChoicesIgnoreDragsAndStillAcceptTaps() {
        launch()
        element("liveModePicker").tap()
        visible("choice.captions")
        element("choice.captions").swipeLeft()
        visible("choice.captions")
        XCTAssertFalse(element("startButton").exists)
        element("choice.translated_captions").tap()
        visible("startButton")
        element("optionsButton").tap()
        visible("captionSettingsButton")
        element("captionSettingsButton").swipeLeft()
        visible("captionSettingsButton")
        XCTAssertFalse(element("captionPreview").exists)
        element("captionSettingsButton").tap()
        visible("captionPreview")
    }
    func testLoginIsAnExclusiveScreenAndCodeCanBeCancelled() {
        launch(["--fixture-signed-out", "--fixture-small"])
        visible("loginButton")
        XCTAssertFalse(element("liveModePicker").exists)
        XCTAssertFalse(element("startButton").exists)
        XCTAssertFalse(element("optionsButton").exists)
        element("loginButton").tap()
        XCTAssertTrue(app.staticTexts["ABCD-EFGH"].waitForExistence(timeout: 5))
        app.buttons["Anuluj"].tap()
        XCTAssertFalse(app.staticTexts["ABCD-EFGH"].exists)
        visible("loginButton")
    }
    func testHomeOptionsAndLogoutWithoutScrolling() {
        launch(["--fixture-small"])
        visible("liveModePicker"); visible("sourceLanguagePicker"); visible("targetLanguagePicker"); visible("startButton")
        XCTAssertEqual(app.scrollViews.count, 0)
        element("optionsButton").tap()
        visible("signOutButton")
        XCTAssertEqual(app.scrollViews.count, 0)
        element("signOutButton").tap()
        visible("loginButton")
        XCTAssertFalse(element("startButton").exists)
    }
    func testFielvioContactBannerIsReachableAlongsideSignOut() {
        launch(["--fixture-small"])
        visible("liveModePicker")
        XCTAssertFalse(element("tab.calls").exists)
        element("optionsButton").tap()
        showContactOption("fielvio.contact")
        XCTAssertTrue(element("fielvio.contact").label.contains("fielvio.pl"))
        XCTAssertTrue(element("fielvio.contact").label.contains("ochotę na więcej"))
        visible("signOutButton")
        assertContactOptionsHaveNoOverlap("fielvio.contact")
        capture("fielvio-vox-contact-banner")
        checkFielvioContactDestination()
    }

    func testLargestTextContactOptionAndFullBannerFitInBothOrientations() {
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            launch(["--fixture-small", "--fixture-large"])
            element("optionsButton").tap()
            showContactOption("fielvio.contact.options")
            visible("signOutButton")
            XCTAssertFalse(element("userGuideButton").exists)
            XCTAssertFalse(element("fielvio.contact").exists)
            assertContactOptionsHaveNoOverlap("fielvio.contact.options")
            capture("fielvio-vox-contact-option-\(orientation.rawValue)")
            element("fielvio.contact.options").tap()
            let detail = app.scrollViews["fielvio.contact.detail"]
            let contact = element("fielvio.contact")
            XCTAssertTrue(contact.waitForExistence(timeout: 5))
            XCTAssertTrue(detail.exists)
            XCTAssertTrue(contact.label.contains("ochotę na więcej"))
            capture("fielvio-vox-contact-detail-\(orientation.rawValue)")
            if contact.frame.maxY > detail.frame.maxY {
                detail.swipeUp()
            }
            XCTAssertLessThanOrEqual(contact.frame.maxY, detail.frame.maxY + 2, "The domain can be brought into view")
            XCTAssertGreaterThanOrEqual(detail.frame.intersection(contact.frame).height, 44)
            XCTAssertTrue(contact.isHittable)
            checkFielvioContactDestination()
            app.terminate()
        }
    }

    private func showContactOption(_ identifier: String) {
        for _ in 0..<7 {
            if element(identifier).isHittable { break }
            element("nextPageButton").tap()
        }
        visible(identifier)
    }

    private func assertContactOptionsHaveNoOverlap(_ identifier: String,
                                                   file: StaticString = #filePath, line: UInt = #line) {
        let banner = element(identifier).frame
        for neighbor in ["userGuideButton", "previousPageButton", "pageIndicator", "nextPageButton", "signOutButton"] {
            let item = element(neighbor)
            guard item.exists else { continue }
            XCTAssertFalse(banner.intersects(item.frame), "\(identifier) overlaps \(neighbor)",
                           file: file, line: line)
        }
    }

    private func checkFielvioContactDestination() {
        element("fielvio.contact").tap()
        XCTAssertTrue(app.alerts.staticTexts["https://fielvio.pl/"].waitForExistence(timeout: 5))
    }

    func testLectorHidesCaptionsAndStopRemainsReachableInLandscape() {
        launch(["--fixture-lector", "--fixture-active", "--fixture-dark"])
        XCTAssertFalse(element("captionsPanel").exists)
        visible("stopButton"); visible("pauseButton")
        XCTAssertFalse(element("liveModePicker").isEnabled)
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("stopButton"); visible("pauseButton")
        element("pauseButton").tap()
        visible("startButton"); visible("stopButton")
        element("stopButton").tap()
        XCTAssertTrue(element("liveModePicker").isEnabled)
    }
    func testAccessibilitySizeKeepsPrimaryActionAndOptionsReachable() {
        launch(["--fixture-large", "--fixture-small"])
        visible("startButton"); visible("optionsButton")
        XCTAssertEqual(app.scrollViews.count, 0)
        element("optionsButton").tap()
        // Options may be paginated at accessibility sizes; next pages use explicit buttons.
        for _ in 0..<5 {
            if element("signOutButton").isHittable { break }
            let next = element("nextPageButton")
            XCTAssertTrue(next.isHittable)
            next.tap()
        }
        visible("signOutButton")
    }
    func testProductionBuildHasNoAuthenticatedFixtureSwitch() {
        app = XCUIApplication(bundleIdentifier: "pl.fielvio.captionvoxmobile")
        app.launchArguments = ["--fixture-active", "--fixture-lector", "-AppleLanguages", "(pl)", "-CaptionVoxMobile.language", "pl"]
        app.launch()
        visible("loginButton")
        XCTAssertFalse(element("startButton").exists)
    }
    func testSettingsSlidersAndScrollableLanguageChoicesWork() {
        launch()
        element("targetLanguagePicker").tap()
        scrollToChoice("de", up: false)
        visible("choice.de"); element("choice.de").tap()
        XCTAssertTrue(element("targetLanguagePicker").label.contains("Deutsch"))
        element("swapLanguagesButton").tap()
        XCTAssertTrue(element("sourceLanguagePicker").label.contains("Deutsch"))
        XCTAssertTrue(element("targetLanguagePicker").label.contains("English"))
        element("optionsButton").tap()
        element("captionSettingsButton").tap()
        visible("captionFontSizeSlider"); visible("captionOpacitySlider")
        app.sliders["captionFontSizeSlider"].adjust(toNormalizedSliderPosition: 0.8)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        element("lectorSettingsButton").tap()
        visible("voicePicker"); visible("lectorVolumeSlider")
        app.sliders["lectorVolumeSlider"].adjust(toNormalizedSliderPosition: 0.25)
        XCTAssertEqual(app.scrollViews.count, 0)
    }
    func testLargestTextLoginAndLectorSettingsFit() {
        launch(["--fixture-large", "--fixture-small", "--fixture-signed-out"])
        visible("loginButton")
        element("loginButton").tap()
        if element("copyCodeButton").exists { element("copyCodeButton").tap() }
        visible("continueLoginButton"); visible("cancelLoginButton")
        app.terminate()
        launch(["--fixture-large", "--fixture-small", "--fixture-lector"])
        visible("startButton")
        element("optionsButton").tap()
        for _ in 0..<5 {
            if element("lectorSettingsButton").isHittable { break }
            element("nextPageButton").tap()
        }
        element("lectorSettingsButton").tap()
        if !element("lectorVolumeSlider").exists {
            element("lectorVolumeButton").tap()
        }
        visible("lectorVolumeSlider")
        XCTAssertEqual(app.scrollViews.count, 0)
    }
    func testAllSupportedLanguagesHaveReachableMainActions() {
        for language in ["en", "pl", "de", "fr", "es", "it"] {
            launch(["--fixture-language", language, "--fixture-small"])
            visible("liveModePicker"); visible("sourceLanguagePicker"); visible("targetLanguagePicker"); visible("startButton")
            XCTAssertFalse(app.staticTexts.allElementsBoundByIndex.contains { $0.label.hasPrefix("mobile.") }, language)
            element("optionsButton").tap(); visible("signOutButton")
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "Options-\(language)"; shot.lifetime = .keepAlways; add(shot)
            app.terminate()
        }
    }
    func testSelectedAppLanguageControlsHelpPreviewAndLiteOnPolishSystem() {
        let expectations = [
            ("en", "Choose a mode", "Read captions comfortably in your language.", "Page 1 of 5", "5 minutes a day, shared by all three modes."),
            ("de", "Wähle einen Modus", "Lies Untertitel bequem in deiner Sprache.", "Seite 1 von 5", "5 Minuten täglich, gemeinsam für alle drei Modi."),
            ("fr", "Choisissez un mode", "Lisez les sous-titres dans votre langue.", "Page 1 sur 5", "5 minutes par jour au total pour les trois modes.")
        ]
        for (language, title, preview, page, allowance) in expectations {
            launch(["--fixture-language", language, "--fixture-lite"])
            element("optionsButton").tap(); element("userGuideButton").tap()
            visible("helpCardTitle")
            XCTAssertEqual(element("helpCardTitle").label, title)
            XCTAssertEqual(element("pageIndicator").label, page)
            capture("Localized-help-\(language)")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            element("captionSettingsButton").tap(); visible("captionPreview")
            XCTAssertEqual(element("captionPreview").value as? String, preview)
            app.navigationBars.buttons.element(boundBy: 0).tap()
            app.navigationBars.buttons.element(boundBy: 0).tap()
            element("liteBanner").tap(); visible("liteInfoText")
            XCTAssertTrue(element("liteInfoText").label.contains(allowance), element("liteInfoText").label)
            app.terminate()
        }
    }

    func testModeListOpensAtSelectedModeAndKeepsItAfterRotation() {
        launch(["--fixture-large", "--fixture-lector"])
        element("liveModePicker").tap()
        visible("choice.lector"); XCTAssertTrue(element("choice.lector").isSelected)
        rotateAndWaitForLayout(.landscapeLeft, elementIDs: ["modeChoiceList", "choice.lector"])
        visible("choice.lector"); XCTAssertTrue(element("choice.lector").isSelected)
        rotateAndWaitForLayout(.portrait, elementIDs: ["modeChoiceList", "choice.lector"])
        visible("choice.lector"); XCTAssertTrue(element("choice.lector").isSelected)
    }

    func testActiveLectorDoesNotClaimItIsStillWaitingForAudio() {
        launch(["--fixture-lector", "--fixture-active"])
        XCTAssertTrue(app.staticTexts["Słuchaj tłumaczenia podczas korzystania z innej aplikacji."].exists)
        XCTAssertFalse(app.staticTexts["Czekamy na dźwięk"].exists)
        visible("pauseButton"); visible("stopButton")
    }

    func testLandscapeCaptionSliderShowsItsCurrentValue() {
        launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("optionsButton"); element("optionsButton").tap()
        element("captionSettingsButton").tap(); element("captionSizeButton").tap()
        visible("captionFontSizeSlider"); visible("captionAdjustmentValue")
        XCTAssertEqual(element("captionAdjustmentValue").label, "24")
        app.sliders["captionFontSizeSlider"].adjust(toNormalizedSliderPosition: 1)
        XCTAssertEqual(element("captionAdjustmentValue").label, "44")
    }

    func testLandscapeAccessibilityConfigurationKeepsLocalizedLabels() {
        launch(["--fixture-large"])
        XCUIDevice.shared.orientation = .landscapeLeft
        // Native NavigationLink combines label children. Visual text is checked in screenshots, not child counts.
        visible("liveModePicker"); visible("languageSettingsButton")
        capture("AX-landscape-readable-home")
        XCTAssertEqual(element("liveModePicker").label, "Tłumaczone napisy")
        XCTAssertEqual(element("languageSettingsButton").label, "Języki")
        element("optionsButton").tap(); element("captionSettingsButton").tap()
        visible("captionSizeButton"); visible("captionBackgroundButton")
        XCTAssertEqual(element("captionSizeButton").label, "Rozmiar tekstu")
        XCTAssertEqual(element("captionBackgroundButton").label, "Krycie tła")
        capture("AX-landscape-readable-configuration")
    }

    func testChangingAppLanguageUpdatesNewScreensWithoutRelaunch() {
        launch(["--fixture-language", "en"])
        element("optionsButton").tap(); element("uiLanguageButton").tap()
        scrollToChoice("de", up: false); element("choice.de").tap()
        visible("signOutButton")
        XCTAssertEqual(element("signOutButton").label, "Von OpenAI abmelden")
        element("userGuideButton").tap()
        visible("helpCardTitle")
        XCTAssertEqual(element("helpCardTitle").label, "Wähle einen Modus")
        XCTAssertEqual(element("pageIndicator").label, "Seite 1 von 5")
    }

    func testLongLocalizedCopyFitsIntermediateTextSizesOnSmallScreen() {
        for (language, size) in [("de", "xxxLarge"), ("fr", "accessibility1")] {
            launch(["--fixture-language", language, "--fixture-text-size", size, "--fixture-small", "--fixture-lite"])
            visible("liveModePicker"); visible("startButton"); visible("liteBanner")
            XCTAssertEqual(app.scrollViews.count, 0)
            capture("Small-\(language)-\(size)-home")
            element("optionsButton").tap(); visible("signOutButton")
            for _ in 0..<4 {
                if element("userGuideButton").isHittable { break }
                element("nextPageButton").tap()
            }
            visible("userGuideButton"); capture("Small-\(language)-\(size)-options")
            element("signOutButton").tap(); visible("loginButton")
            element("loginButton").tap()
            visible("copyCodeButton"); element("copyCodeButton").tap()
            visible("continueLoginButton"); visible("cancelLoginButton")
            XCTAssertEqual(app.scrollViews.count, 0)
            capture("Small-\(language)-\(size)-login")
            app.terminate()
        }
    }

    func testNativeBackLabelUsesAppLanguageOnPolishSystem() {
        launch(["--fixture-language", "en", "--fixture-large", "--fixture-small"])
        element("optionsButton").tap(); element("captionSettingsButton").tap()
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.exists)
        XCTAssertTrue(["Back", "Options"].contains(back.label), "Unexpected native Back label: \(back.label)")
        capture("English-navigation-on-Polish-system")
    }

    func testAllSixLanguagesKeepLiteActionsReachableAtLargestText() {
        for language in ["en", "pl", "de", "fr", "es", "it"] {
            for landscape in [false, true] {
                XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
                launch(["--fixture-language", language, "--fixture-large", "--fixture-lite", "--fixture-active"] + (landscape ? [] : ["--fixture-small"]))
                visible("liveModePicker"); visible("languageSettingsButton"); visible("liteBanner")
                visible("captionsPanel"); visible("pauseButton"); visible("stopButton"); visible("optionsButton")
                XCTAssertEqual(app.scrollViews.count, 0)
                for selection in ["liveModePicker", "languageSettingsButton"] {
                    XCTAssertFalse(element(selection).frame.intersects(element("liteBanner").frame))
                    XCTAssertFalse(element(selection).frame.intersects(element("captionsPanel").frame))
                }
                XCTAssertLessThanOrEqual(element("captionsPanel").frame.maxY, element("stopButton").frame.minY)
                capture("AX-\(language)-\(landscape ? "landscape" : "portrait")")
                app.terminate()
            }
        }
    }

    func testCodeLoginKeepsEveryActionVisibleInSixLanguagesAtLargestText() {
        for language in ["en", "pl", "de", "fr", "es", "it"] {
            for landscape in [false, true] {
                XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
                launch(["--fixture-language", language, "--fixture-large", "--fixture-signed-out"] + (landscape ? [] : ["--fixture-small"]))
                visible("welcomeDescription"); visible("loginPrivacy"); visible("loginButton")
                XCTAssertLessThanOrEqual(element("loginButton").frame.maxY, element("loginPrivacy").frame.minY)
                capture("Login-start-AX-\(language)-\(landscape ? "landscape" : "portrait")")
                element("loginButton").tap()
                visible("deviceCode"); visible("copyCodeButton"); visible("cancelLoginButton")
                capture("Login-copy-AX-\(language)-\(landscape ? "landscape" : "portrait")")
                element("copyCodeButton").tap()
                visible("loginCodeInstructions"); visible("continueLoginButton")
                visible("codeBackButton"); visible("cancelLoginButton")
                XCTAssertEqual(app.scrollViews.count, 0)
                capture("Login-AX-\(language)-\(landscape ? "landscape" : "portrait")")
                element("codeBackButton").tap()
                visible("deviceCode"); visible("copyCodeButton"); visible("cancelLoginButton")
                element("cancelLoginButton").tap(); visible("loginButton")
                app.terminate()
            }
        }
    }

    private func assertRemovedLanguageChoicesAreAbsent(file: StaticString = #filePath, line: UInt = #line) {
        for code in ["pt", "nl", "cs", "uk", "ro"] {
            XCTAssertFalse(element("choice.\(code)").exists, "Removed language: \(code)", file: file, line: line)
        }
    }

    func testRemovedAndUnsupportedSystemLanguagesUseTheSharedEnglishFallback() {
        for choice in ["", "ro"] {
            launch(["--fixture-language", choice, "--fixture-system-languages", "pt-PT,nl-NL,cs-CZ,uk-UA,ro-RO"])
            visible("startButton")
            element("optionsButton").tap(); visible("signOutButton")
            XCTAssertEqual(element("signOutButton").label, "Sign out of OpenAI")
            element("uiLanguageButton").tap()
            visible("choice.automatic"); XCTAssertTrue(element("choice.automatic").isSelected)
            assertRemovedLanguageChoicesAreAbsent()
            app.terminate()
        }
    }

    func testAutomaticLanguageUsesTheFirstSupportedSystemPreference() {
        launch(["--fixture-language", "", "--fixture-system-languages", "pt-PT,de-DE,fr-FR"])
        element("optionsButton").tap(); visible("signOutButton")
        XCTAssertEqual(element("signOutButton").label, "Von OpenAI abmelden")
    }
    func testLargestTextLandscapeKeepsStopReachable() {
        launch(["--fixture-large", "--fixture-active", "--fixture-lector"])
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("stopButton"); visible("pauseButton"); visible("optionsButton")
        XCTAssertEqual(element("pauseButton").label, "Pauza")
        XCTAssertEqual(element("stopButton").label, "Zatrzymaj")
        assertMinimumHitHeight(element("pauseButton"))
        assertMinimumHitHeight(element("stopButton"))
        element("pauseButton").tap()
        visible("startButton"); visible("stopButton")
        XCTAssertEqual(element("startButton").label, "Wznów")
        assertMinimumHitHeight(element("startButton"))
        XCTAssertEqual(app.scrollViews.count, 0)
    }

    private func capture(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name; picture.lifetime = .keepAlways; add(picture)
    }

    func testLargestTextLandscapeLoginKeepsEachStepVisible() {
        launch(["--fixture-large", "--fixture-signed-out", "--fixture-auth-pending"])
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("loginButton"); element("loginButton").tap()
        visible("deviceCode"); visible("copyCodeButton"); visible("cancelLoginButton")
        capture("AX-landscape-copy-code")
        element("copyCodeButton").tap()
        visible("loginCodeInstructions"); visible("continueLoginButton"); visible("cancelLoginButton")
        capture("AX-landscape-open-OpenAI")
        element("continueLoginButton").tap()
        visible("liveStatus"); visible("cancelLoginButton")
        XCTAssertFalse(element("continueLoginButton").exists)
        capture("AX-landscape-confirming-login")
    }

    func testCodeScreenExplainsCopyAndOpenAISteps() {
        launch(["--fixture-signed-out"])
        element("loginButton").tap()
        visible("deviceCode"); visible("copyCodeButton")
        XCTAssertEqual(element("copyCodeButton").label, "Skopiuj ten kod")
        XCTAssertTrue(app.staticTexts["Zaloguj się kontem ChatGPT i wklej kod."].exists)
        capture("Login-code-steps")
        element("copyCodeButton").tap()
        XCTAssertEqual(element("copyCodeButton").label, "Kod skopiowany")
        visible("continueLoginButton")
        XCTAssertEqual(element("continueLoginButton").label, "Otwórz stronę OpenAI")
        element("continueLoginButton").tap()
        visible("startButton")
    }

    func testLandscapeCaptionsAndTheirPreviewUseTheFullContentWidth() {
        launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("captionsPanel")
        XCTAssertGreaterThan(element("captionsPanel").frame.width, app.frame.width * 0.75)
        capture("Landscape-full-width-captions")
        element("optionsButton").tap()
        visible("captionSettingsButton"); element("captionSettingsButton").tap()
        visible("captionPreview")
        XCTAssertGreaterThan(element("captionPreview").frame.width, app.frame.width * 0.75)
        capture("Landscape-full-width-caption-preview")
        XCTAssertEqual(app.scrollViews.count, 0)
    }
    func testPendingLoginShowsProgressAndCanBeCancelledAtBothTextSizes() {
        for extra in [[], ["--fixture-large", "--fixture-small"]] {
            launch(["--fixture-signed-out", "--fixture-auth-pending"] + extra)
            element("loginButton").tap()
            visible("copyCodeButton"); element("copyCodeButton").tap()
            visible("continueLoginButton"); element("continueLoginButton").tap()
            visible("liveStatus"); visible("cancelLoginButton")
            XCTAssertTrue(element("liveStatus").label.contains("Sprawdzamy logowanie"))
            XCTAssertFalse(element("continueLoginButton").exists)
            XCTAssertFalse(element("startButton").exists)
            XCTAssertTrue(app.activityIndicators.firstMatch.exists)
            element("cancelLoginButton").tap()
            visible("loginButton")
            app.terminate()
        }
    }

    func testRetryLoginRemainsReachableAtLargestTextSize() {
        launch(["--fixture-auth-retry", "--fixture-large", "--fixture-small"])
        visible("loginButton"); visible("liveStatus")
        XCTAssertTrue(element("liveStatus").label.contains("Spróbuj ponownie"))
        element("loginButton").tap()
        visible("copyCodeButton"); visible("cancelLoginButton")
    }

    func testLargestTextLandscapeCaptionsAndPreviewRemainWide() {
        launch(["--fixture-large", "--fixture-active"])
        XCUIDevice.shared.orientation = .landscapeLeft
        visible("captionsPanel"); visible("stopButton"); visible("pauseButton")
        XCTAssertGreaterThan(element("captionsPanel").frame.width, app.frame.width * 0.75)
        element("optionsButton").tap()
        visible("captionSettingsButton"); element("captionSettingsButton").tap()
        visible("captionPreview"); visible("captionSizeButton"); visible("captionBackgroundButton")
        XCTAssertGreaterThan(element("captionPreview").frame.width, app.frame.width * 0.75)
        element("captionSizeButton").tap()
        visible("captionFontSizeSlider")
        app.sliders["captionFontSizeSlider"].adjust(toNormalizedSliderPosition: 1)
        visible("captionPreview"); visible("captionFontSizeSlider")
        XCTAssertGreaterThan(element("captionPreview").frame.width, app.frame.width * 0.75)
        XCTAssertEqual(app.scrollViews.count, 0)
    }

    func testLectorVolumeRemainsAdjustableDuringSessionWithoutPrioritySetting() {
        launch(["--fixture-lector", "--fixture-active"])
        element("optionsButton").tap(); element("lectorSettingsButton").tap()
        for id in ["lectorPriorityButton", "lectorPriorityToggle", "lectorPriorityHint"] {
            XCTAssertFalse(element(id).exists, "Removed priority setting remains: \(id)")
        }
        visible("voicePicker"); visible("lectorVolumeSlider")
        XCTAssertFalse(element("voicePicker").isEnabled, "Voice selection stays locked during a session")
        let volume = app.sliders["lectorVolumeSlider"]
        XCTAssertTrue(volume.isEnabled)
        let initialVolume = volume.value as? String
        volume.adjust(toNormalizedSliderPosition: 0.25)
        let changedVolume = volume.value as? String
        XCTAssertNotNil(changedVolume)
        XCTAssertNotEqual(changedVolume, initialVolume)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        element("lectorSettingsButton").tap()
        visible("lectorVolumeSlider")
        XCTAssertEqual(volume.value as? String, changedVolume)
        for id in ["lectorPriorityButton", "lectorPriorityToggle", "lectorPriorityHint"] {
            XCTAssertFalse(element(id).exists, "Removed priority setting reappeared: \(id)")
        }
        capture("Lector-volume-without-priority-setting")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        visible("stopButton"); visible("pauseButton")
        XCTAssertEqual(app.scrollViews.count, 0)
    }

    func testLectorVolumeWithoutPrioritySettingFitsLargestTextInBothOrientations() {
        for landscape in [false, true] {
            XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            launch(["--fixture-large", "--fixture-lector", "--fixture-active"] + (landscape ? [] : ["--fixture-small"]))
            let orientationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (self.app.frame.width > self.app.frame.height) == landscape
            }, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [orientationReady], timeout: 5), .completed)
            visible("optionsButton")
            element("optionsButton").tap()
            visible("captionSettingsButton")
            for _ in 0..<4 {
                if element("lectorSettingsButton").isHittable { break }
                element("nextPageButton").tap()
            }
            visible("lectorSettingsButton"); element("lectorSettingsButton").tap()
            for id in ["lectorPriorityButton", "lectorPriorityToggle", "lectorPriorityHint"] {
                XCTAssertFalse(element(id).exists, "Removed priority setting remains: \(id)")
            }
            visible("voicePicker"); visible("lectorVolumeButton")
            assertMinimumHitHeight(element("lectorVolumeButton"))
            XCTAssertFalse(element("voicePicker").isEnabled, "Voice selection stays locked during a session")
            XCTAssertEqual(app.scrollViews.count, 0)
            element("lectorVolumeButton").tap()
            visible("lectorVolumeSlider")
            let volume = app.sliders["lectorVolumeSlider"]
            XCTAssertTrue(volume.isEnabled)
            let initialVolume = volume.value as? String
            volume.adjust(toNormalizedSliderPosition: 0.25)
            XCTAssertNotNil(volume.value as? String)
            XCTAssertNotEqual(volume.value as? String, initialVolume)
            capture(landscape ? "AX-landscape-lector-volume" : "AX-portrait-lector-volume")
            XCTAssertEqual(app.scrollViews.count, 0)
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
    }

    func testLiteBannerShowsDailyBalanceAndHonestFullVersionInformation() {
        launch(["--fixture-lite"])
        visible("liteBanner"); visible("startButton")
        XCTAssertTrue(element("liteBanner").label.contains("Lite"))
        XCTAssertTrue((element("liteBanner").value as? String ?? "").contains("05:00"))
        XCTAssertTrue(element("liteBanner").label.contains("5 minut dziennie. Pełna wersja bez dziennego limitu."))
        capture("Lite-main-daily-balance")
        element("liteBanner").tap()
        visible("liteInfoText")
        XCTAssertTrue(element("liteInfoText").label.contains("łącznie na wszystkie trzy tryby"))
        XCTAssertTrue(element("liteInfoText").label.contains("Pełna wersja bez dziennego limitu."))
        XCTAssertTrue(element("liteInfoText").label.contains("Link do pobrania wkrótce."))
        XCTAssertFalse(element("downloadFullVersionLink").exists)
        XCTAssertEqual(app.scrollViews.count, 0)
        capture("Lite-full-information-without-download-URL")
    }

    func testLiteRemainingTimeUsesMinutesAndSecondsAndFullEditionHasNoBanner() {
        launch(["--fixture-lite", "--fixture-remaining", "65", "--fixture-small"])
        visible("liteBanner")
        XCTAssertTrue((element("liteBanner").value as? String ?? "").contains("01:05"))
        XCTAssertTrue(element("startButton").isEnabled)
        app.terminate()
        launch(["--fixture-remaining", "0"])
        XCTAssertFalse(element("liteBanner").exists)
        XCTAssertTrue(element("startButton").isEnabled)
    }

    func testLiteExhaustionDisablesStartAndExplainsTheDailyLimit() {
        launch(["--fixture-lite", "--fixture-remaining", "0", "--fixture-small"])
        visible("liteBanner"); visible("startButton")
        XCTAssertTrue((element("liteBanner").value as? String ?? "").contains("00:00"))
        XCTAssertTrue(element("liteBanner").label.contains("Dzisiejszy limit wykorzystany"))
        XCTAssertFalse(element("startButton").isEnabled)
        XCTAssertTrue(element("liveStatus").label.contains("Dzisiejszy limit wykorzystany"))
        XCTAssertEqual(app.scrollViews.count, 0)
    }

    func testLiteDownloadLinkUsesTheProvidedURL() {
        launch(["--fixture-lite", "--fixture-full-url"])
        element("liteBanner").tap()
        visible("downloadFullVersionLink")
        XCTAssertEqual(element("downloadFullVersionLink").label, "Pobierz pełną wersję")
        assertMinimumHitHeight(element("downloadFullVersionLink"))
        XCTAssertFalse(element("liteInfoText").label.contains("Link do pobrania wkrótce."))
        element("downloadFullVersionLink").tap()
        XCTAssertTrue(app.alerts.staticTexts["https://example.test/captionvox-full"].waitForExistence(timeout: 5))
    }

    func testLiteCompactLayoutPreservesFullWidthCaptionsAndOptionsAtBothTextSizesAndOrientations() {
        for large in [false, true] {
            for landscape in [false, true] {
                XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
                launch(["--fixture-lite", "--fixture-active"] + (large ? ["--fixture-large"] : []) + (landscape ? [] : ["--fixture-small"]))
                let orientationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    (self.app.frame.width > self.app.frame.height) == landscape
                }, object: app)
                XCTAssertEqual(XCTWaiter.wait(for: [orientationReady], timeout: 5), .completed)
                visible("liteBanner"); visible("optionsButton"); visible("pauseButton"); visible("stopButton"); visible("captionsPanel")
                assertMinimumHitHeight(element("liteBanner"))
                XCTAssertGreaterThan(element("captionsPanel").frame.width, (landscape ? app.frame.width : 375) * 0.75)
                XCTAssertEqual(app.scrollViews.count, 0)
                capture("Lite-\(large ? "AX" : "regular")-\(landscape ? "landscape" : "portrait")")
                element("optionsButton").tap()
                visible("captionSettingsButton"); element("captionSettingsButton").tap()
                visible("captionPreview")
                XCTAssertGreaterThan(element("captionPreview").frame.width, (landscape ? app.frame.width : 375) * 0.75)
                XCTAssertEqual(app.scrollViews.count, 0)
                app.terminate()
            }
        }
    }

    func testLiteInformationAndDownloadRemainReachableAtLargestTextInBothOrientations() {
        for landscape in [false, true] {
            XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            launch(["--fixture-lite", "--fixture-large", "--fixture-full-url"] + (landscape ? [] : ["--fixture-small"]))
            let orientationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (self.app.frame.width > self.app.frame.height) == landscape
            }, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [orientationReady], timeout: 5), .completed)
            visible("liteBanner"); element("liteBanner").tap()
            visible("liteInfoText")
            for _ in 0..<12 {
                if element("downloadFullVersionLink").isHittable { break }
                visible("nextPageButton"); element("nextPageButton").tap()
                visible("liteInfoText")
            }
            visible("downloadFullVersionLink")
            assertMinimumHitHeight(element("downloadFullVersionLink"))
            XCTAssertEqual(app.scrollViews.count, 0)
            capture("Lite-info-AX-\(landscape ? "landscape" : "portrait")")
            app.terminate()
        }
    }

    func testLiteLoginFitsLargestTextInBothOrientations() {
        for landscape in [false, true] {
            XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            launch(["--fixture-lite", "--fixture-large", "--fixture-signed-out"] + (landscape ? [] : ["--fixture-small"]))
            let orientationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (self.app.frame.width > self.app.frame.height) == landscape
            }, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [orientationReady], timeout: 5), .completed)
            visible("loginButton")
            let title = app.staticTexts["FielvioVox Lite"]
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            XCTAssertTrue(title.isHittable)
            XCTAssertTrue(app.frame.contains(title.frame), "Lite title is clipped: \(title.frame)")
            XCTAssertFalse(element("startButton").exists)
            XCTAssertFalse(element("optionsButton").exists)
            XCTAssertEqual(app.scrollViews.count, 0)
            capture("Lite-login-AX-\(landscape ? "landscape" : "portrait")")
            app.terminate()
        }
    }

    func testLiteInformationWithoutDownloadURLFitsLargestTextInBothOrientations() {
        for landscape in [false, true] {
            XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
            launch(["--fixture-lite", "--fixture-large"] + (landscape ? [] : ["--fixture-small"]))
            let orientationReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (self.app.frame.width > self.app.frame.height) == landscape
            }, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [orientationReady], timeout: 5), .completed)
            visible("liteBanner"); element("liteBanner").tap()
            var readText: [String] = []
            for _ in 0..<12 {
                visible("liteInfoText")
                readText.append(element("liteInfoText").label)
                XCTAssertFalse(element("downloadFullVersionLink").exists)
                XCTAssertEqual(app.scrollViews.count, 0)
                let next = element("nextPageButton")
                if !next.exists || !next.isEnabled { break }
                visible("nextPageButton")
                assertMinimumHitHeight(next)
                next.tap()
            }
            let information = readText.joined(separator: " ")
            XCTAssertTrue(information.contains("5 minut dziennie, łącznie na wszystkie trzy tryby."))
            XCTAssertTrue(information.contains("Pełna wersja bez dziennego limitu."))
            XCTAssertTrue(information.contains("Link do pobrania wkrótce."))
            capture("Lite-info-no-URL-AX-\(landscape ? "landscape" : "portrait")")
            app.terminate()
        }
    }

}
