import XCTest
import CoreGraphics
@testable import VeilCore

final class DisplayLayoutTests: XCTestCase {
    private let right = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    private let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    private let lower = CGRect(x: 0, y: -1117, width: 1728, height: 1117)
    func testThreeDisplayArrangementUsesOneWorld() throws {
        let world = try XCTUnwrap(DisplayLayout.union(of: [right, left, lower]))
        XCTAssertEqual(world, CGRect(x: -1920, y: -1117, width: 3840, height: 2197))
        let rightSeam = DisplayLayout.scenePoint(local: CGPoint(x: 0, y: 540), display: right, world: world)
        let leftSeam = DisplayLayout.scenePoint(local: CGPoint(x: 1920, y: 540), display: left, world: world)
        XCTAssertEqual(rightSeam, leftSeam)
        let bottomSeam = DisplayLayout.scenePoint(local: CGPoint(x: 864, y: 1117), display: lower, world: world)
        let topSeam = DisplayLayout.scenePoint(local: CGPoint(x: 864, y: 0), display: right, world: world)
        XCTAssertEqual(bottomSeam, topSeam)
    }
    func testDetachedOrInvalidDisplaysDoNotProduceInfiniteCanvas() {
        XCTAssertNil(DisplayLayout.union(of: []))
        XCTAssertNil(DisplayLayout.union(of: [.null, .infinite, .zero]))
        XCTAssertEqual(DisplayLayout.union(of: [right, .null, .infinite]), right)
    }
}
