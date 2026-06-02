import XCTest
@testable import ChessAI

final class ChessAITests: XCTestCase {
    func testVersionMarkerExists() {
        XCTAssertFalse(ChessAI.version.isEmpty)
    }
}
