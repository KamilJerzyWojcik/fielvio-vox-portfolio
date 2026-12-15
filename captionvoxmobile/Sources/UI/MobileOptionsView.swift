import SwiftUI

struct MobileOptionsView<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 70
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = 0
    private let entries: [(MobileRoute, MobileStringKey, String, String)] = [
        (.captions, .captionSettings, "textformat.size", "captionSettingsButton"),
        (.lector, .lectorSettings, "headphones", "lectorSettingsButton"),
        (.uiLanguage, .uiLanguage, "globe", "uiLanguageButton"),
        (.privacy, .privacyPolicy, "hand.raised", "privacyPolicyButton"),
        (.help, .userGuide, "book", "userGuideButton"),
    ]

    var body: some View {
        GeometryReader { geometry in
            let itemCount = entries.count + 1
            let estimatedCapacity = max(1, min(itemCount, Int((geometry.size.height - 170) / rowHeight)))
            let capacity = typeSize.isAccessibilitySize ? 1 : estimatedCapacity
            let pageCount = (itemCount + capacity - 1) / capacity
            let visiblePage = min(page, pageCount - 1)
            VStack(spacing: 12) {
                VStack(spacing: 12) {
                    ForEach(visiblePage * capacity..<min(itemCount, (visiblePage + 1) * capacity), id: \.self) { index in
                        if index == entries.count {
                            contactOption
                        } else {
                            let entry = entries[index]
                            NavigationLink(value: entry.0) {
                                MobileRow(title: entry.1, symbol: entry.2)
                            }.buttonStyle(.plain).accessibilityIdentifier(entry.3)
                        }
                    }
                    Spacer(minLength: 0)
                    if pageCount > 1 {
                        MobilePageFooter(page: visiblePage, count: pageCount,
                            previous: { page = max(0, visiblePage - 1) }, next: { page = min(pageCount - 1, visiblePage + 1) })
                    }
                }
                .mobilePageSwipe(page: $page, count: pageCount)
                if model.signOutBusy || model.errorCode != nil {
                    MobileStatusView(key: model.statusKey, failed: model.errorCode != nil, busy: model.signOutBusy)
                }
                Button(role: .destructive) { model.signOut() } label: {
                    MobileLabel(.signOut, systemImage: "rectangle.portrait.and.arrow.right")
                }.buttonStyle(MobileActionStyle(prominent: false, destructive: true))
                    .disabled(model.signOutBusy).accessibilityIdentifier("signOutButton")
            }.padding(20)
        }
        .mobileTitle(.settings)
    }

    @ViewBuilder private var contactOption: some View {
        if typeSize.isAccessibilitySize {
            NavigationLink(value: MobileRoute.fielvioContact) {
                MobileRow(title: .privacyContactTitle, symbol: "envelope")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("fielvio.contact.options")
        } else {
            MobileFielvioBanner()
        }
    }
}

struct MobileFielvioContactView: View {
    var body: some View {
        ScrollView {
            MobileFielvioBanner()
                .frame(maxWidth: 640)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("fielvio.contact.detail")
        .mobileTitle(.privacyContactTitle)
    }
}

struct MobileCaptionSettings<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geometry in
            let separate = typeSize.isAccessibilitySize || geometry.size.height < 450
            let wide = geometry.size.width > geometry.size.height
            VStack(spacing: wide ? 12 : 24) {
                preview
                if wide { compactSettings }
                else { settings(separate: separate) }
                Spacer(minLength: 0)
            }.padding(20)
        }.mobileTitle(.captionSettings)

    }
    private var preview: some View {
        MobileCaptionPanel(text: MobileLocalization.text(.captionSample, locale: locale), fontSize: model.captionFontSize,
                           backgroundOpacity: model.captionBackgroundOpacity, preview: true)
    }
    private var compactSettings: some View {
        HStack(spacing: 12) {
            NavigationLink(value: MobileRoute.captionSize) {
                MobileCompactRow(title: .captionSize, symbol: "textformat.size")
            }.buttonStyle(.plain).mobileAccessibilityLabel(.captionSize)
                .accessibilityValue(Text(verbatim: MobileLocalization.number(Int(model.captionFontSize), locale: locale)))
                .accessibilityIdentifier("captionSizeButton")
            NavigationLink(value: MobileRoute.captionBackground) {
                MobileCompactRow(title: .captionBackground, symbol: "circle.lefthalf.filled")
            }.buttonStyle(.plain).mobileAccessibilityLabel(.captionBackground)
                .accessibilityValue(Text(verbatim: MobileLocalization.percent(model.captionBackgroundOpacity, locale: locale)))
                .accessibilityIdentifier("captionBackgroundButton")
        }
    }
    @ViewBuilder private func settings(separate: Bool) -> some View {
        if separate {
            VStack(spacing: 12) {
                NavigationLink(value: MobileRoute.captionSize) { MobileRow(title: .captionSize, value: MobileLocalization.number(Int(model.captionFontSize), locale: locale), symbol: "textformat.size") }
                    .buttonStyle(.plain).accessibilityIdentifier("captionSizeButton")
                NavigationLink(value: MobileRoute.captionBackground) { MobileRow(title: .captionBackground, value: MobileLocalization.percent(model.captionBackgroundOpacity, locale: locale), symbol: "circle.lefthalf.filled") }
                    .buttonStyle(.plain).accessibilityIdentifier("captionBackgroundButton")
            }
        } else {
            VStack(spacing: 24) {
                MobileCaptionSlider(model: model, adjustsSize: true)
                MobileCaptionSlider(model: model, adjustsSize: false)
            }.padding(18).background(MobilePalette.surface, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

struct MobileCaptionAdjustment<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    let adjustsSize: Bool
    @Environment(\.locale) private var locale
    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > geometry.size.height
            VStack(spacing: wide ? 12 : 32) {
                MobileCaptionPanel(text: MobileLocalization.text(.captionSample, locale: locale), fontSize: model.captionFontSize,
                                   backgroundOpacity: model.captionBackgroundOpacity, preview: true)
                MobileCaptionSlider(model: model, adjustsSize: adjustsSize, compact: wide)
                Spacer(minLength: 0)
            }.padding(20)
        }.mobileTitle(adjustsSize ? .captionSize : .captionBackground)
    }
}

private struct MobileCaptionSlider<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    let adjustsSize: Bool
    @Environment(\.locale) private var locale
    var compact = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if compact {
                HStack(spacing: 16) {
                    slider
                    valueLabel
                }
            } else {
                MobileText(adjustsSize ? .captionSize : .captionBackground).font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                slider
                valueLabel
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var slider: some View {
        if adjustsSize {
            Slider(value: Binding(get: { model.captionFontSize }, set: model.setCaptionFontSize), in: 18...44, step: 1)
                .frame(minHeight: 44).mobileAccessibilityLabel(.captionSize)
                .accessibilityValue(Text(verbatim: formattedValue))
                .accessibilityIdentifier("captionFontSizeSlider")
        } else {
            Slider(value: Binding(get: { model.captionBackgroundOpacity }, set: model.setCaptionBackgroundOpacity), in: 0.2...1, step: 0.01)
                .frame(minHeight: 44).mobileAccessibilityLabel(.captionBackground)
                .accessibilityValue(Text(verbatim: formattedValue))
                .accessibilityIdentifier("captionOpacitySlider")
        }
    }

    private var formattedValue: String {
        adjustsSize ? MobileLocalization.number(Int(model.captionFontSize), locale: locale)
            : MobileLocalization.percent(model.captionBackgroundOpacity, locale: locale)
    }

    private var valueLabel: some View {
        Text(verbatim: formattedValue).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
            .fixedSize()
            .accessibilityIdentifier("captionAdjustmentValue")
    }
}

struct MobileLectorSettings<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        GeometryReader { geometry in
            Group {
                if geometry.size.width > geometry.size.height {
                    HStack(alignment: .top, spacing: 12) {
                        NavigationLink(value: MobileRoute.voice) {
                            MobileCompactRow(title: .voice, value: model.voice.capitalized, symbol: "waveform")
                        }.buttonStyle(.plain).disabled(model.selectionLocked)
                            .mobileAccessibilityLabel(.voice).accessibilityValue(Text(verbatim: model.voice.capitalized))
                            .accessibilityIdentifier("voicePicker")
                        volumeLink(compact: true)
                    }.frame(maxHeight: .infinity, alignment: .top)
                } else if typeSize.isAccessibilitySize {
                    VStack(spacing: 12) {
                        voice
                        volumeLink(compact: false)
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: 20) {
                        voice
                        MobileLectorVolumeControl(model: model)
                        Spacer(minLength: 0)
                    }
                }
            }.padding(20)
        }.mobileTitle(.lectorSettings)
    }
    private var voice: some View {
        NavigationLink(value: MobileRoute.voice) {
            MobileRow(title: .voice, value: model.voice.capitalized, symbol: "waveform")
        }.buttonStyle(.plain).disabled(model.selectionLocked).accessibilityIdentifier("voicePicker")
    }
    private func volumeLink(compact: Bool) -> some View {
        NavigationLink(value: MobileRoute.lectorVolume) {
            if compact { MobileCompactRow(title: .lectorVolume, symbol: "speaker.wave.2") }
            else { MobileRow(title: .lectorVolume, value: MobileLocalization.percent(model.lectorVolume, locale: locale), symbol: "speaker.wave.2") }
        }.buttonStyle(.plain).mobileAccessibilityLabel(.lectorVolume)
            .accessibilityValue(Text(verbatim: MobileLocalization.percent(model.lectorVolume, locale: locale)))
            .accessibilityIdentifier("lectorVolumeButton")
    }
}

struct MobileLectorVolumePage<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    var body: some View {
        VStack { MobileLectorVolumeControl(model: model); Spacer(minLength: 0) }
            .padding(20).mobileTitle(.lectorVolume)
    }
}

private struct MobileLectorVolumeControl<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MobileText(.lectorVolume).font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            Slider(value: Binding(get: { model.lectorVolume }, set: model.setLectorVolume), in: 0...1, step: 0.01)
                .frame(minHeight: 44).mobileAccessibilityLabel(.lectorVolume)
                .accessibilityValue(Text(verbatim: MobileLocalization.percent(model.lectorVolume, locale: locale)))
                .accessibilityIdentifier("lectorVolumeSlider")
            Text(verbatim: MobileLocalization.percent(model.lectorVolume, locale: locale)).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(MobilePalette.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}
