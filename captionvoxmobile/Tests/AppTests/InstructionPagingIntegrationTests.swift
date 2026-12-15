import XCTest
import SwiftUI
import UIKit
@testable import FielvioVox

@MainActor
final class InstructionPagingIntegrationTests: XCTestCase {
    func testSmallLandscapeInstructionShowsTheWholeParagraph() async throws {
        let root = MobileHelpView()
            .environment(\.locale, Locale(identifier: "pl"))
            .environment(\.dynamicTypeSize, .large)
            .frame(width: 667, height: 297)
        let host = UIHostingController(rootView: root)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previous = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKey() }
        try await Task.sleep(for: .milliseconds(300))
        host.view.layoutIfNeeded()
        func descendants(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(descendants) }
        let paragraph = MobileLocalization.text(.helpChooseBody, locale: Locale(identifier: "pl"))
        let label = try XCTUnwrap(descendants(host.view).compactMap { $0 as? UILabel }.first { $0.text == paragraph })
        let needed = label.sizeThatFits(CGSize(width: label.bounds.width, height: .greatestFiniteMagnitude))
        XCTAssertGreaterThanOrEqual(label.bounds.height + 0.5, needed.height,
            "Complete paragraph must fit: bounds=\(label.bounds), needed=\(needed), text=\(paragraph)")
        let textBounds = (paragraph as NSString).boundingRect(
            with: CGSize(width: label.bounds.width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: label.font!], context: nil)
        XCTAssertGreaterThanOrEqual(label.bounds.height + 0.5, ceil(textBounds.height))
    }

    func testDraggingHostedInstructionMovesTitleAndBodyTogether() async throws {
        let host = UIHostingController(rootView: MobileHelpView().environment(\.locale, Locale(identifier: "pl")))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previous = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKey() }
        try await Task.sleep(for: .milliseconds(250))
        host.view.layoutIfNeeded()
        func descendants(_ view: UIView) -> [UIView] {
            [view] + view.subviews.flatMap(descendants)
        }
        let views = descendants(host.view)
        let pager = try XCTUnwrap(views.compactMap { $0 as? UIScrollView }.first(where: \.isPagingEnabled),
            "The guide must move whole pages while dragging, not replace text in place")
        let title = try XCTUnwrap(views.compactMap { $0 as? UILabel }.first { $0.text == "Wybierz tryb" })
        let bodyText = MobileLocalization.text(.helpChooseBody, locale: Locale(identifier: "pl"))
        let body = try XCTUnwrap(views.compactMap { $0 as? UILabel }.first { $0.text == bodyText })
        let titleBefore = title.convert(title.bounds, to: window)
        let bodyBefore = body.convert(body.bounds, to: window)
        let offset = pager.contentOffset
        let distance = pager.bounds.width * 0.3
        pager.setContentOffset(CGPoint(x: offset.x + distance, y: offset.y), animated: false)
        host.view.layoutIfNeeded()
        let titleAfter = title.convert(title.bounds, to: window)
        let bodyAfter = body.convert(body.bounds, to: window)
        XCTAssertEqual(titleBefore.minX - titleAfter.minX, distance, accuracy: 2)
        XCTAssertEqual(bodyBefore.minX - bodyAfter.minX, distance, accuracy: 2)
        XCTAssertEqual(titleBefore.minY, titleAfter.minY, accuracy: 2)
        pager.setContentOffset(offset, animated: false)
    }
}
