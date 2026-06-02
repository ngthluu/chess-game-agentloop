import XCTest
@testable import ChessEngine

final class ChessEngineTests: XCTestCase {
    func testStartPositionFENRoundTrip() throws {
        let position = try Position(fen: Position.startFEN)

        XCTAssertEqual(position.fen, Position.startFEN)
        XCTAssertEqual(Position.start.fen, Position.startFEN)
    }

    func testKnownFENRoundTrips() throws {
        let fens = [
            "r3k2r/p1ppqpb1/bn2pnp1/2P5/1p2P3/2N2N2/PP1PBPPP/R2QKB1R w KQkq - 0 1",
            "rnbq1rk1/pppp1ppp/4pn2/8/1bPP4/2N2N2/PP2PPPP/R1BQKB1R w KQ - 2 5",
            "8/8/8/3pP3/8/8/8/4K2k w - d6 0 2",
        ]

        for fen in fens {
            XCTAssertEqual(try Position(fen: fen).fen, fen)
        }
    }

    func testPiecePlacementQueries() throws {
        let position = try Position(fen: Position.startFEN)

        XCTAssertEqual(position.piece(at: Square(algebraic: "a1")!), Piece(color: .white, type: .rook))
        XCTAssertEqual(position.piece(at: Square(algebraic: "e1")!), Piece(color: .white, type: .king))
        XCTAssertEqual(position.piece(at: Square(algebraic: "d8")!), Piece(color: .black, type: .queen))
        XCTAssertEqual(position.piece(at: Square(algebraic: "h7")!), Piece(color: .black, type: .pawn))
        XCTAssertNil(position.piece(at: Square(algebraic: "e4")!))
    }

    func testPositionMetadataFromFEN() throws {
        let position = try Position(fen: "8/8/8/3pP3/8/8/8/4K2k w - d6 7 42")

        XCTAssertEqual(position.sideToMove, .white)
        XCTAssertTrue(position.castlingRights.isEmpty)
        XCTAssertEqual(position.enPassantTarget, Square(algebraic: "d6"))
        XCTAssertEqual(position.halfmoveClock, 7)
        XCTAssertEqual(position.fullmoveNumber, 42)
    }
}
