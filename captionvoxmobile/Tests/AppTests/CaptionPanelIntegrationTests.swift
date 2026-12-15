import XCTest
import UIKit
import SwiftUI
@testable import FielvioVox

@MainActor
final class CaptionPanelIntegrationTests: XCTestCase {
    private var fixtureText: String {
        "Bilet kosztuje trzydzieści dolarów, nie trzynaście. Spotkanie zaczyna się we wtorek o dziewiątej piętnaście. Przynieś trzy dokumenty. Numer sali to dwadzieścia cztery, nie czterdzieści dwa."
    }

    func testHostedPanelReallyDisplaysTwoLinesAfterPixelRounding() async throws {
        let host = UIHostingController(rootView: MobileCaptionPanel(text: fixtureText,
            fontSize: 24, backgroundOpacity: 0.82).frame(width: 362))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let previous = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKey() }
        try await Task.sleep(for: .milliseconds(50))
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        func find(in view: UIView) -> RollingCaptionTextView? {
            if let caption = view as? RollingCaptionTextView { return caption }
            return view.subviews.lazy.compactMap { find(in: $0) }.first
        }
        let caption = try XCTUnwrap(find(in: host.view))
        caption.layoutIfNeeded()
        XCTAssertEqual(caption.visibleLineCount, 2, "Actual UIKit bounds: \(caption.bounds)")
        XCTAssertTrue(caption.visibleText.hasSuffix("nie czterdzieści dwa."))
    }

}
