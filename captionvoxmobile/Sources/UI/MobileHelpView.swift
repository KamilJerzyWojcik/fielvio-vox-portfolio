import SwiftUI

/// Short illustrated instructions. Longer Dynamic Type copy uses extra pages,
/// while the image yields its space to readable, fully scaled text.
struct MobileHelpView: View {
    @State private var page = 0
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 17
    @ScaledMetric(relativeTo: .title3) private var titleFontSize: CGFloat = 20
    @ScaledMetric(relativeTo: .footnote) private var footerFontSize: CGFloat = 13

    private let topics: [MobileHelpTopic] = [
        .init(id: "choose", titleKey: .helpChooseTitle, bodyKey: .helpChooseBody, image: "HelpChoose"),
        .init(id: "listen", titleKey: .helpListenTitle, bodyKey: .helpListenBody, image: "HelpChoose"),
        .init(id: "captions", titleKey: .helpCaptionsTitle, bodyKey: .helpCaptionsBody, image: "HelpCaptions"),
        .init(id: "lector", titleKey: .helpLectorTitle, bodyKey: .helpLectorBody, image: "HelpLector"),
        .init(id: "privacy", titleKey: .helpPrivacyTitle, bodyKey: .helpPrivacyBody, image: nil),
    ]

    var body: some View {
        GeometryReader { geometry in
            let layout = layout(for: geometry.size)
            let pages = paginate(width: layout.textWidth, height: layout.textHeight)
            let visiblePage = min(page, pages.count - 1)
            VStack(spacing: 12) {
                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, item in
                        card(item, layout: layout)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .accessibilityHidden(index != visiblePage)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .background(MobilePagingNavigationGuard().allowsHitTesting(false))
                .accessibilityIdentifier("instructionPages")
                MobilePageFooter(page: visiblePage, count: pages.count,
                    previous: { move(to: max(0, visiblePage - 1)) },
                    next: { move(to: min(pages.count - 1, visiblePage + 1)) })
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("helpPager")
            .padding(20)
            .onChange(of: pages) { oldPages, newPages in
                // Rotation and text-size changes keep the reader in the same topic.
                let oldPage = oldPages[min(page, oldPages.count - 1)]
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    page = newPages.firstIndex(where: { $0.id == oldPage.id })
                        ?? newPages.firstIndex(where: { $0.topic.id == oldPage.topic.id }) ?? 0
                }
            }
        }
        .mobileTitle(.userGuide)
    }

    private func move(to destination: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { page = destination }
    }

    @ViewBuilder private func card(_ page: MobileHelpPage, layout: MobileHelpLayout) -> some View {
        if layout.horizontalArtwork {
            HStack(alignment: .top, spacing: 20) {
                artwork(page.topic, width: layout.artworkWidth, height: layout.artworkHeight)
                copy(page).frame(width: layout.textWidth, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                if layout.artworkHeight > 0 {
                    artwork(page.topic, width: layout.artworkWidth, height: layout.artworkHeight)
                }
                copy(page).frame(width: layout.textWidth, alignment: .leading)
            }
        }
    }

    private func copy(_ page: MobileHelpPage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title = page.title {
                MobileInformationText(text: title, font: titleFont)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("helpCardTitle")
            }
            if let body = page.body {
                MobileInformationText(text: body, font: bodyFont)
                    .accessibilityIdentifier("helpCardBody")
            }
        }
    }

    private func artwork(_ topic: MobileHelpTopic, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if let image = topic.image {
                Image(image).resizable().scaledToFit().padding(8)
            } else {
                Image(systemName: "lock.shield")
                    .font(.system(size: min(width, height) * 0.45, weight: .light))
                    .foregroundStyle(MobilePalette.accent)
            }
        }
        .frame(width: width, height: height)
        .background(MobilePalette.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("helpArtwork")
        .accessibilityHidden(true)
    }

    private var bodyFont: UIFont { .systemFont(ofSize: bodyFontSize) }
    private var titleFont: UIFont { .systemFont(ofSize: titleFontSize, weight: .semibold) }

    private func layout(for size: CGSize) -> MobileHelpLayout {
        let width = max(1, size.width - 40)
        let footerHeight = max(44, ceil(UIFont.systemFont(ofSize: footerFontSize).lineHeight))
        let height = max(bodyFont.lineHeight, size.height - 40 - footerHeight - 12)
        let wide = size.width > size.height
        let illustrate = !typeSize.isAccessibilitySize && height >= 180
        if wide && illustrate {
            let artworkWidth = min(260, width * 0.38)
            return .init(textWidth: width - artworkWidth - 20, textHeight: height,
                artworkWidth: artworkWidth, artworkHeight: height, horizontalArtwork: true)
        }
        let artworkHeight = illustrate ? min(220, height * 0.44) : 0
        return .init(textWidth: width, textHeight: height - artworkHeight - (illustrate ? 16 : 0),
            artworkWidth: width, artworkHeight: artworkHeight, horizontalArtwork: false)
    }

    private func paginate(width: CGFloat, height: CGFloat) -> [MobileHelpPage] {
        topics.flatMap { topic in
            let title = localized(topic.titleKey)
            let body = localized(topic.bodyKey)
            let titleHeight = MobileTextPagination.measuredHeight(title, font: titleFont, width: width)
            let bodyHeight = MobileTextPagination.measuredHeight(body, font: bodyFont, width: width)
            if titleHeight + 10 + bodyHeight > height {
                // A long instruction gets the full reading area. Show its title
                // once, then continue the body without repeating that heading.
                let titles = MobileTextPagination.pages(title, font: titleFont, width: width, height: height)
                let bodies = MobileTextPagination.pages(body, font: bodyFont, width: width, height: height)
                return titles.enumerated().map {
                    MobileHelpPage(topic: topic, fragment: $0.offset, title: $0.element, body: nil)
                } + bodies.enumerated().map {
                    MobileHelpPage(topic: topic, fragment: titles.count + $0.offset, title: nil, body: $0.element)
                }
            }
            return [MobileHelpPage(topic: topic, fragment: 0, title: title, body: body)]
        }
    }

    private func localized(_ key: MobileStringKey) -> String {
        MobileLocalization.text(key, locale: locale)
    }
}

private struct MobileHelpTopic: Equatable {
    let id: String
    let titleKey: MobileStringKey
    let bodyKey: MobileStringKey
    let image: String?
}

private struct MobileHelpPage: Equatable {
    let topic: MobileHelpTopic
    let fragment: Int
    let title: String?
    let body: String?
    var id: String { "\(topic.id).\(fragment)" }
}

private struct MobileHelpLayout {
    let textWidth: CGFloat
    let textHeight: CGFloat
    let artworkWidth: CGFloat
    let artworkHeight: CGFloat
    let horizontalArtwork: Bool
}
