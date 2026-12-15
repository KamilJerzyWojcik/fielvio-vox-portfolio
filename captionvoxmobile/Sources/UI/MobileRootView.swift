import SwiftUI

enum MobileRoute: Hashable {
    case options, mode, languages, source, target, captions, captionSize, captionBackground
    case lector, lectorVolume, voice, uiLanguage, help, privacy, liteInfo, fielvioContact
}

struct MobileRootView<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @Binding var language: String
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if model.signedIn {
                NavigationStack {
                    MobileLiveView(model: model)
                        .navigationDestination(for: MobileRoute.self) { route in
                            MobileDestination(route: route, model: model, language: $language)
                        }
                }
            } else {
                MobileLoginView(model: model)
            }
        }
        .tint(MobilePalette.accent)
        .background(MobilePalette.background.ignoresSafeArea())
        .alert(MobileLocalization.text(.audioConsentTitle, locale: locale),
               isPresented: Binding(get: { model.audioConsentRequested },
                                    set: { if !$0 { model.respondToAudioConsent(allow: false) } })) {
            Button(role: .cancel) { model.respondToAudioConsent(allow: false) } label: { MobileText(.cancel) }
            Button { model.respondToAudioConsent(allow: true) } label: { MobileText(.audioConsentAllow) }
        } message: { MobileText(.audioConsentBody) }
    }
}

private struct MobileDestination<Model: MobileScreenModel>: View {
    let route: MobileRoute
    @ObservedObject var model: Model
    @Binding var language: String

    var body: some View {
        Group {
            switch route {
            case .options: MobileOptionsView(model: model)
            case .mode: MobileModeChoiceView(model: model)
            case .languages: MobileLanguageSettings(model: model)
            case .source:
                MobileChoiceList(title: .sourceLanguage, listID: "languageChoiceList", entries: sourceEntries, selected: model.source) { model.selectSource($0) }
                    .disabled(model.selectionLocked)
            case .target:
                MobileChoiceList(title: .targetLanguage, listID: "languageChoiceList", entries: model.availableTargets.map { .init(id: $0.code, title: $0.nativeName) }, selected: model.target) { model.selectTarget($0) }
                    .disabled(model.selectionLocked)
            case .captions: MobileCaptionSettings(model: model)
            case .captionSize: MobileCaptionAdjustment(model: model, adjustsSize: true)
            case .captionBackground: MobileCaptionAdjustment(model: model, adjustsSize: false)
            case .lector: MobileLectorSettings(model: model)
            case .lectorVolume: MobileLectorVolumePage(model: model)
            case .voice:
                MobileChoiceList(title: .voice, listID: "voiceChoiceList", entries: model.voiceNames.map { .init(id: $0, title: $0.capitalized) }, selected: model.voice) { model.selectVoice($0) }
                    .disabled(model.selectionLocked)
            case .uiLanguage:
                MobileChoiceList(title: .uiLanguage, listID: "languageChoiceList", entries: [.init(id: "", key: .automatic)] + model.languages.map { .init(id: $0.code, title: $0.nativeName) }, selected: language) { language = $0 }
            case .help: MobileHelpView()
            case .privacy: MobilePrivacyView()
            case .fielvioContact: MobileFielvioContactView()
            case .liteInfo: MobileLiteInfoView(fullVersionURL: model.fullVersionURL)
            }
        }
        .background(MobilePalette.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var sourceEntries: [MobileChoiceEntry] {
        (model.mode == .captions ? [.init(id: "auto", key: .automatic)] : [])
            + model.languages.map { .init(id: $0.code, title: $0.nativeName) }
    }
}
