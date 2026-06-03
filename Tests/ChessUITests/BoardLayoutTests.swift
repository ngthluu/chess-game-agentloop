import ChessEngine
import XCTest
@testable import ChessUI

final class BoardLayoutTests: XCTestCase {
    func testSquarePointMappingForWhiteOrientation() {
        XCTAssertEqual(BoardLayout.point(for: Square(algebraic: "a8")!, isFlipped: false), BoardPoint(row: 0, column: 0))
        XCTAssertEqual(BoardLayout.point(for: Square(algebraic: "h1")!, isFlipped: false), BoardPoint(row: 7, column: 7))
        XCTAssertEqual(BoardLayout.square(at: BoardPoint(row: 6, column: 4), isFlipped: false).algebraic, "e2")
    }

    func testSquarePointMappingForBlackOrientation() {
        XCTAssertEqual(BoardLayout.point(for: Square(algebraic: "h1")!, isFlipped: true), BoardPoint(row: 0, column: 0))
        XCTAssertEqual(BoardLayout.point(for: Square(algebraic: "a8")!, isFlipped: true), BoardPoint(row: 7, column: 7))
        XCTAssertEqual(BoardLayout.square(at: BoardPoint(row: 6, column: 4), isFlipped: true).algebraic, "d7")
    }

    func testCoordinateLabelsFollowOrientation() {
        XCTAssertEqual(BoardLayout.rankLabel(forRow: 0, isFlipped: false), "8")
        XCTAssertEqual(BoardLayout.rankLabel(forRow: 7, isFlipped: false), "1")
        XCTAssertEqual(BoardLayout.fileLabel(forColumn: 0, isFlipped: false), "a")
        XCTAssertEqual(BoardLayout.fileLabel(forColumn: 7, isFlipped: false), "h")

        XCTAssertEqual(BoardLayout.rankLabel(forRow: 0, isFlipped: true), "1")
        XCTAssertEqual(BoardLayout.rankLabel(forRow: 7, isFlipped: true), "8")
        XCTAssertEqual(BoardLayout.fileLabel(forColumn: 0, isFlipped: true), "h")
        XCTAssertEqual(BoardLayout.fileLabel(forColumn: 7, isFlipped: true), "a")
    }

    func testCornerSquareColorsMatchChessBoardOrientation() {
        XCTAssertTrue(BoardLayout.isLightSquare(Square(algebraic: "h1")!))
        XCTAssertFalse(BoardLayout.isLightSquare(Square(algebraic: "a1")!))
        XCTAssertTrue(BoardLayout.isLightSquare(Square(algebraic: "a8")!))
        XCTAssertFalse(BoardLayout.isLightSquare(Square(algebraic: "h8")!))
    }
}
