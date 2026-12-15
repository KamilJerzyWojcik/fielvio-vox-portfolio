import XCTest
import SwiftUI
import UIKit
@testable import FielvioVox

@MainActor
final class PagingNavigationTests: XCTestCase {
    func testVisibleHelpReservesContentSwipesAndRestoresNavigationAcrossPushAndPop() async throws {
        let fixture = try NavigationFixture()
        defer { fixture.close() }
        let navigation = fixture.navigation
        let plain = UIHostingController(rootView: Text("Ordinary page"))
        navigation.pushViewController(plain, animated: false)
        try await settle(navigation)
        let contentPop = try XCTUnwrap(navigation.interactiveContentPopGestureRecognizer)
        let edgePop = try XCTUnwrap(navigation.interactivePopGestureRecognizer)
        contentPop.isEnabled = true
        edgePop.isEnabled = true
        let contentDelegate = contentPop.delegate
        let edgeDelegate = edgePop.delegate

        let firstHelp = UIHostingController(rootView: MobileHelpView())
        navigation.pushViewController(firstHelp, animated: false)
        try await settle(navigation)
        XCTAssertTrue(navigation.topViewController === firstHelp)
        XCTAssertFalse(contentPop.isEnabled, "Visible help must reserve content swipes for its pages")
        XCTAssertTrue(edgePop.isEnabled, "The system edge-back gesture must remain available")

        let secondHelp = UIHostingController(rootView: MobileHelpView())
        navigation.pushViewController(secondHelp, animated: false)
        try await settle(navigation)
        XCTAssertFalse(contentPop.isEnabled, "Moving between two pagers must keep content-pop disabled")
        XCTAssertTrue(edgePop.isEnabled)

        let followingPage = UIHostingController(rootView: Text("Another ordinary page"))
        navigation.pushViewController(followingPage, animated: false)
        try await settle(navigation)
        XCTAssertTrue(navigation.topViewController === followingPage)
        XCTAssertTrue(contentPop.isEnabled, "An ordinary page must recover its content-back gesture")
        XCTAssertTrue(edgePop.isEnabled)

        navigation.popViewController(animated: false)
        try await settle(navigation)
        XCTAssertTrue(navigation.topViewController === secondHelp)
        XCTAssertFalse(contentPop.isEnabled, "Returning to a pager must reserve content swipes again")
        XCTAssertTrue(edgePop.isEnabled)

        navigation.popViewController(animated: false)
        try await settle(navigation)
        XCTAssertTrue(navigation.topViewController === firstHelp)
        XCTAssertFalse(contentPop.isEnabled, "Removing one pager must not release the visible pager's reservation")
        XCTAssertTrue(edgePop.isEnabled)

        navigation.popViewController(animated: false)
        try await settle(navigation)
        XCTAssertTrue(navigation.topViewController === plain)
        XCTAssertTrue(contentPop.isEnabled)
        XCTAssertTrue(edgePop.isEnabled)
        XCTAssertTrue(contentPop.delegate === contentDelegate)
        XCTAssertTrue(edgePop.delegate === edgeDelegate)
    }

    func testLeavingHelpPreservesAnInitiallyDisabledContentPopGesture() async throws {
        let fixture = try NavigationFixture()
        defer { fixture.close() }
        let navigation = fixture.navigation
        navigation.pushViewController(UIHostingController(rootView: Text("Ordinary page")), animated: false)
        try await settle(navigation)
        let contentPop = try XCTUnwrap(navigation.interactiveContentPopGestureRecognizer)
        let edgePop = try XCTUnwrap(navigation.interactivePopGestureRecognizer)
        contentPop.isEnabled = false
        edgePop.isEnabled = true

        navigation.pushViewController(UIHostingController(rootView: MobileHelpView()), animated: false)
        try await settle(navigation)
        XCTAssertFalse(contentPop.isEnabled)
        XCTAssertTrue(edgePop.isEnabled)

        navigation.popViewController(animated: false)
        try await settle(navigation)
        XCTAssertFalse(contentPop.isEnabled, "The guard must restore the original value, including false")
        XCTAssertTrue(edgePop.isEnabled)
    }

    private func settle(_ navigation: UINavigationController) async throws {
        navigation.view.setNeedsLayout()
        navigation.view.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(50))
        navigation.view.layoutIfNeeded()
    }

    @MainActor private final class NavigationFixture {
        let window: UIWindow
        let navigation: UINavigationController
        private let previousWindow: UIWindow?

        init() throws {
            let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
            previousWindow = scene.windows.first(where: \.isKeyWindow)
            navigation = UINavigationController(rootViewController: UIHostingController(rootView: Text("Root")))
            window = UIWindow(windowScene: scene)
            window.rootViewController = navigation
            window.makeKeyAndVisible()
        }

        func close() {
            window.isHidden = true
            window.rootViewController = nil
            previousWindow?.makeKey()
        }
    }
}
