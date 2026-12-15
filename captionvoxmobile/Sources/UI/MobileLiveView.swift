import SwiftUI

struct MobileLiveView<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > geometry.size.height
            let compactLite = wide || typeSize.isAccessibilitySize || geometry.size.height < 680
            Group {
                if model.statusKey == .capturePaused || model.statusKey == .audioRoutePaused {
                    VStack(spacing: 12) {
                        if wide {
                            HStack(spacing: 12) {
                                if model.isLite && !typeSize.isAccessibilitySize {
                                    MobileLiteBanner(model: model, compact: true).frame(maxWidth: 220)
                                }
                                compactConfiguration()
                            }
                        } else {
                            if model.isLite { MobileLiteBanner(model: model, compact: compactLite) }
                            if model.isLite && typeSize.isAccessibilitySize { compactConfiguration(stacked: true) }
                            else { configuration }
                        }
                        Spacer(minLength: 0)
                        if wide && typeSize.isAccessibilitySize {
                            HStack(spacing: model.isLite ? 12 : 24) {
                                interruptionMessage
                                VStack(spacing: 12) {
                                    if model.isLite { MobileLiteBanner(model: model, compact: true) }
                                    sessionActionLayout(stacked: !model.isLite)
                                }.frame(width: model.isLite ? 200 : 76)
                            }
                        } else {
                            interruptionMessage
                            Spacer(minLength: 0)
                            sessionButtons
                        }
                    }
                } else if wide && model.mode != .lector {
                    VStack(spacing: 8) {
                        HStack(spacing: 12) {
                            if model.isLite { MobileLiteBanner(model: model, compact: true).frame(maxWidth: 220) }
                            compactConfiguration()
                        }
                        output.frame(maxWidth: .infinity, maxHeight: .infinity)
                        HStack(spacing: 16) {
                            status.frame(maxWidth: .infinity, alignment: .leading)
                            if typeSize.isAccessibilitySize { sessionButtons.frame(width: 156) }
                            else { sessionButtons.frame(maxWidth: .infinity) }
                        }
                    }
                } else if wide {
                    VStack(spacing: 8) {
                        if model.isLite {
                            HStack(spacing: 12) {
                                MobileLiteBanner(model: model, compact: true).frame(maxWidth: 220)
                                compactConfiguration()
                            }
                            HStack(spacing: 24) {
                                output.frame(maxWidth: .infinity, maxHeight: .infinity)
                                controls.frame(maxWidth: .infinity)
                            }
                        } else {
                            HStack(spacing: 24) {
                                Group {
                                    if typeSize.isAccessibilitySize { compactConfiguration(stacked: true) }
                                    else { configuration }
                                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                VStack(spacing: 12) {
                                    if !typeSize.isAccessibilitySize {
                                        output.frame(maxWidth: .infinity, maxHeight: .infinity)
                                    } else { Spacer(minLength: 0) }
                                    controls
                                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                    }
                } else {
                    VStack(spacing: model.isLite ? 12 : 16) {
                        if model.isLite { MobileLiteBanner(model: model, compact: compactLite) }
                        if model.isLite && typeSize.isAccessibilitySize { compactConfiguration(stacked: true) }
                        else { configuration }
                        output.frame(maxWidth: .infinity, maxHeight: .infinity)
                        controls
                    }
                }
            }
            .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(MobilePalette.background.ignoresSafeArea())
        .mobileBrandTitle()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: MobileRoute.options) {
                    MobileIconLabel("slider.horizontal.3")
                        .font(.system(size: 20, weight: .medium))
                }
                .mobileAccessibilityLabel(.settings)
                .accessibilityIdentifier("optionsButton")
            }
        }

    }

    private var configuration: some View {
        VStack(spacing: 10) {
            NavigationLink(value: MobileRoute.mode) {
                MobileRow(title: typeSize.isAccessibilitySize ? model.mode.compactPresentationKey : model.mode.key, symbol: model.mode.presentationSymbol)
            }.buttonStyle(.plain).disabled(model.selectionLocked)
                .mobileAccessibilityLabel(model.mode.key).accessibilityIdentifier("liveModePicker")
            if typeSize.isAccessibilitySize {
                NavigationLink(value: MobileRoute.languages) {
                    MobileRow(title: .languages, symbol: "globe")
                }.buttonStyle(.plain).disabled(model.selectionLocked).accessibilityIdentifier("languageSettingsButton")
            } else {
                MobileLanguageControls(model: model)
            }
        }.frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var output: some View {
        if model.mode == .lector {
            VStack(spacing: 16) {
                Image(systemName: "headphones")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(MobilePalette.accent)
                    .frame(width: 80, height: 80)
                    .background(MobilePalette.accent.opacity(0.08), in: Circle())
                    .accessibilityHidden(true)
                if !typeSize.isAccessibilitySize {
                    MobileText(.lectorHint)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("lectorHint")
                }
            }
            .accessibilityIdentifier("lectorState")
        } else {
            MobileCaptionPanel(
                text: model.mode == .captions ? model.original : model.translated,
                fontSize: model.captionFontSize,
                backgroundOpacity: model.captionBackgroundOpacity)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) { status; sessionButtons }
            .frame(maxWidth: .infinity)
    }

    private var status: some View {
        MobileStatusView(key: model.statusKey, failed: model.errorCode != nil,
            busy: model.signOutBusy || model.statusKey == .connecting || model.statusKey == .stopping)
    }

    private var interruptionMessage: some View {
        MobileText(model.statusKey)
            .font(.footnote)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("liveStatus")
    }

    private var sessionButtons: some View {
        sessionActionLayout(stacked: false)
    }

    private func sessionActionLayout(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if model.active {
                Button { model.stopSession(pause: true) } label: {
                    actionLabel(.pause, symbol: "pause.fill")
                }.buttonStyle(MobileActionStyle(prominent: false))
                    .mobileAccessibilityLabel(.pause)
                    .disabled(model.statusKey == .stopping || model.signOutBusy)
                    .accessibilityIdentifier("pauseButton")
                stopButton
            } else {
                Button { model.start(resuming: model.paused) } label: {
                    actionLabel(model.paused ? .resume : .start, symbol: "play.fill")
                }.buttonStyle(MobileActionStyle()).disabled(!model.canStart)
                    .mobileAccessibilityLabel(model.paused ? .resume : .start)
                    .accessibilityIdentifier("startButton")
                if model.paused { stopButton }
            }
        }
    }

    private func compactConfiguration(stacked: Bool = false) -> some View {
        Group {
            if stacked {
                VStack(spacing: 8) { compactModeLink; compactLanguagesLink }
            } else {
                HStack(spacing: 12) { compactModeLink; compactLanguagesLink }
            }
        }.disabled(model.selectionLocked)
    }

    private var compactModeLink: some View {
        NavigationLink(value: MobileRoute.mode) {
            MobileCompactRow(title: typeSize.isAccessibilitySize ? model.mode.compactPresentationKey : model.mode.key,
                             symbol: model.mode.presentationSymbol)
        }.buttonStyle(.plain).mobileAccessibilityLabel(model.mode.key)
            .accessibilityIdentifier("liveModePicker")
    }

    private var compactLanguagesLink: some View {
        NavigationLink(value: MobileRoute.languages) {
            MobileCompactRow(title: .languages, value: languageSummary, symbol: "globe")
        }.buttonStyle(.plain).mobileAccessibilityLabel(.languages).accessibilityValue(Text(verbatim: languageSummary))
            .accessibilityIdentifier("languageSettingsButton")
    }

    private var languageSummary: String {
        let source = model.source == "auto" ? MobileLocalization.text(.automatic, locale: locale)
            : model.languages.first(where: { $0.code == model.source })?.nativeName ?? model.source
        guard model.mode != .captions else { return source }
        let target = model.languages.first(where: { $0.code == model.target })?.nativeName ?? model.target
        return "\(source) → \(target)"
    }

    private var stopButton: some View {
        Button(role: .destructive) { model.stopSession(pause: false) } label: {
            actionLabel(.stop, symbol: "stop.fill")
        }.buttonStyle(MobileActionStyle(prominent: false, destructive: true))
            .mobileAccessibilityLabel(.stop)
            .disabled(model.signOutBusy).accessibilityIdentifier("stopButton")
    }

    @ViewBuilder private func actionLabel(_ title: MobileStringKey, symbol: String) -> some View {
        if typeSize.isAccessibilitySize {
            Image(systemName: symbol).font(.system(size: 24, weight: .semibold))
        } else {
            MobileLabel(title, systemImage: symbol)
        }
    }
}

struct MobileLanguageControls<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    var stacked = false

    var body: some View {
        Group {
            if stacked {
                VStack(spacing: 12) { source; if model.mode != .captions { swap; target } }
            } else {
                HStack(spacing: 8) { source; if model.mode != .captions { swap; target } }
            }
        }
        .disabled(model.selectionLocked)
    }

    private var source: some View {
        NavigationLink(value: MobileRoute.source) {
            languageLabel(title: .sourceLanguage, code: model.source)
        }.buttonStyle(.plain).accessibilityIdentifier("sourceLanguagePicker")
    }
    private var target: some View {
        NavigationLink(value: MobileRoute.target) {
            languageLabel(title: .targetLanguage, code: model.target)
        }.buttonStyle(.plain).accessibilityIdentifier("targetLanguagePicker")
    }
    private var swap: some View {
        Button { model.swapLanguages() } label: {
            MobileIconLabel(stacked ? "arrow.up.arrow.down" : "arrow.left.arrow.right")
                .font(.body.weight(.medium))
        }.disabled(!model.canSwapLanguages)
            .mobileAccessibilityLabel(.swapLanguages)
            .accessibilityIdentifier("swapLanguagesButton")
    }
    private func languageLabel(title: MobileStringKey, code: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MobileText(title).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if code == "auto" { MobileText(.automatic).font(.headline).foregroundStyle(.primary) }
            else { Text(verbatim: model.languages.first(where: { $0.code == code })?.nativeName ?? code).font(.headline).foregroundStyle(.primary) }
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .padding(14)
        .mobileCardSurface()
        .contentShape(Rectangle())
    }
}

struct MobileLanguageSettings<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 20) {
                MobileLanguageControls(model: model, stacked: geometry.size.width <= geometry.size.height)
                Spacer(minLength: 0)
            }.padding(20)
        }.mobileTitle(.languages)
    }
}
