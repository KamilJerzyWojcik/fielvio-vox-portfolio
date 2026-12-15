import XCTest
import UIKit
@testable import FielvioVox

final class HelpArtworkTests: XCTestCase {
    func testTutorialIllustrationsArePackagedAndDecodableInTheApplication() throws {
        for name in ["HelpChoose", "HelpCaptions", "HelpLector"] {
            let image = try XCTUnwrap(UIImage(named: name), "Missing bundled help artwork: \(name)")
            XCTAssertGreaterThan(image.size.width, 300)
            XCTAssertGreaterThan(image.size.height, 200)
            XCTAssertEqual(image.size.width / image.size.height, 1.5, accuracy: 0.01)
            XCTAssertGreaterThan(try XCTUnwrap(image.pngData()).count, 10_000)
        }
    }
}
