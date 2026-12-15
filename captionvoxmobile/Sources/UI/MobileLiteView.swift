import SwiftUI

struct MobileLiteBanner<Model: MobileScreenModel>: View {
    @ObservedObject var model: Model
    let compact: Bool
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    private var clock: String {
        MobileLocalization.clock(model.remainingDailySeconds)
    }
    private var remaining: String {
        MobileLocalization.remaining(model.remainingDailySeconds, locale: locale)
    }
    private var accessibilityTitle: String {
        let detail = MobileLocalization.text(model.remainingDailySeconds > 0
            ? .liteDailyAllowance : .liteLimitReached, locale: locale)
        return "\(MobileBrand.liteName). \(detail)"
    }

    var body: some View {
        NavigationLink(value: MobileRoute.liteInfo) {
            Group {
                if compact {
                    HStack(spacing: 10) {
                        if typeSize.isAccessibilitySize {
                            Image(systemName: "hourglass").font(.system(size: 22, weight: .medium))
                        } else { Text(verbatim: MobileBrand.liteLabel).fontWeight(.bold) }
                        Spacer(minLength: 0)
                        Text(verbatim: clock).monospacedDigit()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(.subheadline).lineLimit(1)
                    .padding(.horizontal, 12).frame(minHeight: 44)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(verbatim: MobileBrand.liteName).font(.subheadline.bold())
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                        }
                        Text(verbatim: remaining).font(.subheadline.monospacedDigit())
                        MobileText(model.remainingDailySeconds > 0 ? .liteDailyAllowance : .liteLimitReached)
                            .font(.footnote).fixedSize(horizontal: false, vertical: true)
                    }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .foregroundStyle(MobilePalette.accent)
            .background(MobilePalette.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MobilePalette.accent.opacity(0.14)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityTitle))
        .accessibilityValue(Text(verbatim: remaining))
        .mobileAccessibilityHint(.liteInfo)
        .accessibilityIdentifier("liteBanner")
    }
}

struct MobileLiteInfoView: View {
    let fullVersionURL: URL?
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 17
    @ScaledMetric(relativeTo: .headline) private var actionFontSize: CGFloat = 17
    @ScaledMetric(relativeTo: .footnote) private var footerFontSize: CGFloat = 13
    @State private var page = 0

    private var information: String {
        var keys: [MobileStringKey] = [.liteSharedAllowance, .liteFullAvailable]
        if fullVersionURL == nil { keys.append(.liteFullComingSoon) }
        return keys.map { MobileLocalization.text($0, locale: locale) }.joined(separator: " ")
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width - 48)
            let actionHeight = downloadHeight(width: width)
            let availableHeight = geometry.size.height - 48 - actionHeight - (fullVersionURL == nil ? 0 : 12)
            let font = UIFont.systemFont(ofSize: bodyFontSize)
            let footerHeight = max(44, ceil(UIFont.systemFont(ofSize: footerFontSize).lineHeight))
            let unpaged = MobileTextPagination.pages(information, font: font, width: width, height: availableHeight)
            let pages = unpaged.count == 1 ? unpaged
                : MobileTextPagination.pages(information, font: font, width: width, height: availableHeight - footerHeight - 12)
            let visiblePage = min(page, pages.count - 1)
            VStack(alignment: .leading, spacing: 12) {
                // Use the same UIKit font and wrapping as the paginator. SwiftUI's
                // adaptive body font can otherwise produce more lines than measured.
                MobileInformationText(text: pages[visiblePage], font: font)
                    .frame(width: width)
                    .accessibilityIdentifier("liteInfoText")
                if visiblePage == pages.count - 1, let fullVersionURL {
                    Link(destination: fullVersionURL) {
                        MobileText(.liteDownloadFull)
                            .font(.system(size: actionFontSize, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .buttonStyle(MobileActionStyle())
                    .accessibilityIdentifier("downloadFullVersionLink")
                }
                if pages.count > 1 {
                    MobilePageFooter(page: visiblePage, count: pages.count,
                        previous: { page = max(0, visiblePage - 1) }, next: { page = min(pages.count - 1, visiblePage + 1) })
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .mobilePageSwipe(page: $page, count: pages.count)
            .padding(24)
        }.mobileTitle(.liteInfo)
    }

    private func downloadHeight(width: CGFloat) -> CGFloat {
        guard fullVersionURL != nil else { return 0 }
        let title = MobileLocalization.text(.liteDownloadFull, locale: locale)
        let measured = (title as NSString).boundingRect(with: CGSize(width: max(1, width - 24), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: UIFont.boldSystemFont(ofSize: actionFontSize)], context: nil).height
        return max(54, ceil(measured))
    }
}
