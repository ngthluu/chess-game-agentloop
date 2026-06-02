import ChessEngine
import XCTest
@testable import ChessUI

@MainActor
final class PolishPresentationTests: XCTestCase {
    func testMoveSoundSelectionUsesMoveMetadataAndSilentWhenAssetAbsent() {
        let quietMove = Move(from: Square(algebraic: "a2")!, to: Square(algebraic: "a3")!)
        let captureMove = Move(
            from: Square(algebraic: "e4")!,
            to: Square(algebraic: "d5")!,
            flags: [.capture]
        )
        let promotionMove = Move(
            from: Square(algebraic: "e7")!,
            to: Square(algebraic: "e8")!,
            promotion: .queen,
            flags: [.promotion]
        )
        let castleMove = Move(
            from: Square(algebraic: "e1")!,
            to: Square(algebraic: "g1")!,
            flags: [.castleKingSide]
        )

        XCTAssertEqual(
            MoveSound.for(move: quietMove, metadata: metadata(), availableSounds: [.move]),
            .move
        )
        XCTAssertEqual(
            MoveSound.for(
                move: captureMove,
                metadata: metadata(capturedPiece: Piece(color: .black, type: .pawn)),
                availableSounds: [.capture]
            ),
            .capture
        )
        XCTAssertEqual(
            MoveSound.preferred(
                for: captureMove,
                metadata: metadata(capturedPiece: Piece(color: .black, type: .pawn), givesCheck: true)
            ),
            .check
        )
        XCTAssertEqual(
            MoveSound.preferred(for: castleMove, metadata: metadata(isCastle: true)),
            .castle
        )
        XCTAssertEqual(
            MoveSound.preferred(for: promotionMove, metadata: metadata(isPromotion: true)),
            .promotion
        )
        XCTAssertEqual(
            MoveSound.preferred(for: quietMove, metadata: metadata(givesCheck: true, endsGame: true)),
            .gameEnd
        )
        XCTAssertNil(
            MoveSound.for(
                move: captureMove,
                metadata: metadata(capturedPiece: Piece(color: .black, type: .pawn)),
                availableSounds: [.move]
            )
        )
        XCTAssertNil(MoveSound.for(move: quietMove, metadata: metadata(), availableSounds: []))
    }

    func testGameOverPresentationTextReflectsResultAndReason() {
        let winningMate = GameOverPresentation.make(for: .checkmate(winner: .white), humanSide: .white)
        XCTAssertEqual(winningMate?.result, .win)
        XCTAssertEqual(winningMate?.title, "You Win")
        XCTAssertEqual(winningMate?.subtitle, "White wins by checkmate")
        XCTAssertEqual(winningMate?.reason, "Checkmate")

        let losingMate = GameOverPresentation.make(for: .checkmate(winner: .black), humanSide: .white)
        XCTAssertEqual(losingMate?.result, .loss)
        XCTAssertEqual(losingMate?.title, "You Lose")

        let draw = GameOverPresentation.make(for: .draw("Stalemate"), humanSide: .white)
        XCTAssertEqual(draw?.result, .draw)
        XCTAssertEqual(draw?.title, "Draw")
        XCTAssertEqual(draw?.subtitle, "Stalemate")
        XCTAssertEqual(draw?.reason, "Stalemate")

        let resignation = GameOverPresentation.make(for: .resigned(by: .white), humanSide: .black)
        XCTAssertEqual(resignation?.result, .win)
        XCTAssertEqual(resignation?.subtitle, "White resigned")
        XCTAssertEqual(resignation?.reason, "Resignation")

        XCTAssertNil(GameOverPresentation.make(for: .active, humanSide: .white))
    }

    func testPromotionSheetPresentationTriggersFromPendingPromotion() throws {
        let position = try Position(fen: "k7/4P3/8/8/8/8/8/4K3 w - - 0 1")
        let viewModel = GameViewModel(position: position, moveProvider: InertMoveProvider())

        XCTAssertTrue(viewModel.tapSquare(Square(algebraic: "e7")!))
        XCTAssertTrue(viewModel.tapSquare(Square(algebraic: "e8")!))

        let presentation = PromotionSheetPresentation.make(for: viewModel.pendingPromotion)
        XCTAssertEqual(presentation?.title, "Choose promotion")
        XCTAssertEqual(presentation?.subtitle, "E8 pawn promotion")
        XCTAssertEqual(presentation?.color, .white)
        XCTAssertEqual(presentation?.options, [.queen, .rook, .bishop, .knight])
        XCTAssertNil(PromotionSheetPresentation.make(for: nil))
    }

    func testThemeConstantsExposeChessComPaletteAndSpacing() {
        XCTAssertEqual(Theme.Palette.boardDark, Theme.RGBColor(red: 0.467, green: 0.588, blue: 0.329))
        XCTAssertEqual(Theme.Palette.boardLight, Theme.RGBColor(red: 0.933, green: 0.929, blue: 0.820))
        XCTAssertEqual(Theme.Spacing.panelPadding, 18)
        XCTAssertEqual(Theme.Radius.card, 8)
    }

    private func metadata(
        capturedPiece: Piece? = nil,
        givesCheck: Bool = false,
        endsGame: Bool = false,
        isCastle: Bool = false,
        isPromotion: Bool = false
    ) -> MoveApplicationMetadata {
        MoveApplicationMetadata(
            capturedPiece: capturedPiece,
            givesCheck: givesCheck,
            endsGame: endsGame,
            isCastle: isCastle,
            isPromotion: isPromotion
        )
    }
}
