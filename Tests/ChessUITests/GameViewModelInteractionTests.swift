import ChessEngine
import XCTest
@testable import ChessUI

@MainActor
final class GameViewModelInteractionTests: XCTestCase {
    func testTapSelectsPieceAndTapMovesToLegalTarget() {
        let viewModel = GameViewModel(moveProvider: InertMoveProvider())
        let e2 = Square(algebraic: "e2")!
        let e3 = Square(algebraic: "e3")!
        let e4 = Square(algebraic: "e4")!

        XCTAssertTrue(viewModel.tapSquare(e2))
        XCTAssertEqual(viewModel.selectedSquare, e2)
        XCTAssertEqual(Set(viewModel.legalTargetSquares), Set([e3, e4]))

        XCTAssertTrue(viewModel.tapSquare(e4))
        XCTAssertNil(viewModel.selectedSquare)
        XCTAssertTrue(viewModel.legalTargetSquares.isEmpty)
        XCTAssertEqual(viewModel.position.piece(at: e2), nil)
        XCTAssertEqual(viewModel.position.piece(at: e4), Piece(color: .white, type: .pawn))
        XCTAssertEqual(viewModel.position.sideToMove, .black)
        XCTAssertEqual(viewModel.lastMove?.uci, "e2e4")
    }

    func testIllegalDropLeavesPositionUnchangedAndKeepsLegalTargets() {
        let viewModel = GameViewModel(moveProvider: InertMoveProvider())
        let startFEN = viewModel.position.fen
        let e2 = Square(algebraic: "e2")!
        let e4 = Square(algebraic: "e4")!
        let e5 = Square(algebraic: "e5")!

        XCTAssertTrue(viewModel.beginDrag(from: e2))
        XCTAssertFalse(viewModel.dropPiece(from: e2, to: e5))
        XCTAssertEqual(viewModel.position.fen, startFEN)
        XCTAssertEqual(viewModel.selectedSquare, e2)
        XCTAssertEqual(Set(viewModel.legalTargetSquares), Set([Square(algebraic: "e3")!, e4]))

        XCTAssertTrue(viewModel.dropPiece(from: e2, to: e4))
        XCTAssertEqual(viewModel.position.piece(at: e4), Piece(color: .white, type: .pawn))
        XCTAssertEqual(viewModel.lastMove?.uci, "e2e4")
    }

    func testPromotionRequiresChoiceAndAppliesSelectedPromotion() throws {
        let position = try Position(fen: "k7/4P3/8/8/8/8/8/4K3 w - - 0 1")
        let viewModel = GameViewModel(position: position, moveProvider: InertMoveProvider())
        let e7 = Square(algebraic: "e7")!
        let e8 = Square(algebraic: "e8")!

        XCTAssertTrue(viewModel.tapSquare(e7))
        XCTAssertTrue(viewModel.tapSquare(e8))
        XCTAssertEqual(viewModel.pendingPromotion?.from, e7)
        XCTAssertEqual(viewModel.pendingPromotion?.to, e8)
        XCTAssertEqual(viewModel.pendingPromotion?.color, .white)
        XCTAssertEqual(viewModel.pendingPromotion?.options, [.queen, .rook, .bishop, .knight])
        XCTAssertEqual(viewModel.position.fen, position.fen)

        viewModel.choosePromotion(.rook)

        XCTAssertNil(viewModel.pendingPromotion)
        XCTAssertNil(viewModel.selectedSquare)
        XCTAssertEqual(viewModel.position.piece(at: e8), Piece(color: .white, type: .rook))
        XCTAssertEqual(viewModel.position.sideToMove, .black)
        XCTAssertEqual(viewModel.lastMove, Move(from: e7, to: e8, promotion: .rook, flags: [.promotion]))
    }

    func testCheckSquareTracksSideToMoveKingInCheck() throws {
        let position = try Position(fen: "4k3/8/8/8/8/8/4Q3/4K3 b - - 0 1")
        let viewModel = GameViewModel(position: position, moveProvider: InertMoveProvider())

        XCTAssertEqual(viewModel.checkSquare, Square(algebraic: "e8")!)
    }
}
