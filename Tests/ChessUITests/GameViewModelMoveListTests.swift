import ChessEngine
import XCTest
@testable import ChessUI

@MainActor
final class GameViewModelMoveListTests: XCTestCase {
    func testMoveRowsRecordSANByMoveNumber() {
        let viewModel = GameViewModel(moveProvider: InertMoveProvider())

        play("e2", "e4", in: viewModel)
        play("d7", "d5", in: viewModel)
        play("e4", "d5", in: viewModel)
        play("d8", "d5", in: viewModel)

        XCTAssertEqual(viewModel.moveHistory.map(\.san), ["e4", "d5", "exd5", "Qxd5"])
        XCTAssertEqual(
            viewModel.moveRows,
            [
                MoveListRow(number: 1, whiteSAN: "e4", blackSAN: "d5"),
                MoveListRow(number: 2, whiteSAN: "exd5", blackSAN: "Qxd5"),
            ]
        )
    }

    func testCapturedPiecesAndMaterialDiffUpdateFromMoveHistory() {
        let viewModel = GameViewModel(moveProvider: InertMoveProvider())

        play("e2", "e4", in: viewModel)
        play("d7", "d5", in: viewModel)
        play("e4", "d5", in: viewModel)

        XCTAssertEqual(viewModel.capturedBlackPieces, [.pawn])
        XCTAssertEqual(viewModel.capturedWhitePieces, [])
        XCTAssertEqual(viewModel.materialDiff, 1)
        XCTAssertEqual(viewModel.materialDiffText, "+1")

        play("d8", "d5", in: viewModel)

        XCTAssertEqual(viewModel.capturedBlackPieces, [.pawn])
        XCTAssertEqual(viewModel.capturedWhitePieces, [.pawn])
        XCTAssertEqual(viewModel.materialDiff, 0)
        XCTAssertEqual(viewModel.materialDiffText, "Equal")

        viewModel.undo()

        XCTAssertEqual(viewModel.capturedBlackPieces, [.pawn])
        XCTAssertEqual(viewModel.capturedWhitePieces, [])
        XCTAssertEqual(viewModel.materialDiff, 1)
    }

    private func play(_ from: String, _ to: String, in viewModel: GameViewModel, file: StaticString = #filePath, line: UInt = #line) {
        guard let fromSquare = Square(algebraic: from), let toSquare = Square(algebraic: to) else {
            XCTFail("Invalid square", file: file, line: line)
            return
        }

        XCTAssertTrue(viewModel.tapSquare(fromSquare), file: file, line: line)
        XCTAssertTrue(viewModel.tapSquare(toSquare), file: file, line: line)
    }
}
