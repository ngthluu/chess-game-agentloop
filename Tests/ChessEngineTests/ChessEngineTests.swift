import XCTest
@testable import ChessEngine

final class ChessEngineTests: XCTestCase {
    private let kiwipeteFEN = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"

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

    func testStartPositionPerftCounts() throws {
        let position = try Position(fen: Position.startFEN)

        XCTAssertEqual(position.perft(depth: 1), 20)
        XCTAssertEqual(position.perft(depth: 2), 400)
        XCTAssertEqual(position.perft(depth: 3), 8_902)
        XCTAssertEqual(position.perft(depth: 4), 197_281)
    }

    func testKiwipetePerftCounts() throws {
        let position = try Position(fen: kiwipeteFEN)

        XCTAssertEqual(position.perft(depth: 1), 48)
        XCTAssertEqual(position.perft(depth: 2), 2_039)
        XCTAssertEqual(position.perft(depth: 3), 97_862)
    }

    func testUCIMoveRoundTrip() throws {
        let position = try Position(fen: Position.startFEN)
        let move = try XCTUnwrap(position.move(uci: "e2e4"))

        XCTAssertEqual(move.uci, "e2e4")
        XCTAssertEqual(position.applying(move).fen, "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
    }

    func testUCIPromotionRoundTrip() throws {
        let position = try Position(fen: "k7/4P3/8/8/8/8/8/4K3 w - - 0 1")
        let move = try XCTUnwrap(position.move(uci: "e7e8q"))

        XCTAssertEqual(move.uci, "e7e8q")
        XCTAssertEqual(position.applying(move).piece(at: Square(algebraic: "e8")!), Piece(color: .white, type: .queen))
    }

    func testSANMoveRoundTrip() throws {
        let position = try Position(fen: kiwipeteFEN)
        let move = try XCTUnwrap(position.move(uci: "e1g1"))
        let san = position.san(for: move)

        XCTAssertEqual(san, "O-O")
        XCTAssertEqual(position.move(san: san), move)
    }

    func testFoolsMateReportsCheckmateAndExportsPGN() throws {
        var game = Game()

        try game.apply(uci: "f2f3")
        try game.apply(uci: "e7e5")
        try game.apply(uci: "g2g4")
        let mate = try game.apply(uci: "d8h4")

        XCTAssertEqual(mate.san, "Qh4#")
        XCTAssertTrue(game.state.isCheck)
        XCTAssertEqual(game.currentResult, .checkmate(winner: .black))
        XCTAssertEqual(game.pgn, "1. f3 e5 2. g4 Qh4# 0-1")
    }

    func testStalematePositionDetected() throws {
        let game = try Game(position: Position(fen: "7k/5K2/6Q1/8/8/8/8/8 b - - 0 1"))

        XCTAssertFalse(game.state.isCheck)
        XCTAssertTrue(game.state.legalMoves.isEmpty)
        XCTAssertEqual(game.currentResult, .stalemate)
    }

    func testInsufficientMaterialDetected() throws {
        let game = try Game(position: Position(fen: "7k/8/8/8/8/8/8/KB6 w - - 0 1"))

        XCTAssertEqual(game.currentResult, .insufficientMaterial)
    }

    func testThreefoldRepetitionDetected() throws {
        var game = Game()

        for uci in ["g1f3", "g8f6", "f3g1", "f6g8", "g1f3", "g8f6", "f3g1", "f6g8"] {
            try game.apply(uci: uci)
        }

        XCTAssertEqual(game.currentResult, .threefoldRepetition)
        XCTAssertEqual(game.pgn, "1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 1/2-1/2")
    }

    func testFiftyMoveRuleDetected() throws {
        var game = try Game(position: Position(fen: "4k2r/8/8/8/8/8/8/R3K3 w - - 99 50"))

        try game.apply(uci: "a1a2")

        XCTAssertEqual(game.position.halfmoveClock, 100)
        XCTAssertEqual(game.currentResult, .fiftyMoveRule)
    }

    func testUndoRestoresPositionAndHistory() throws {
        var game = Game()
        let startFEN = game.position.fen

        try game.apply(uci: "e2e4")
        try game.apply(uci: "e7e5")
        let undone = game.undo()

        XCTAssertEqual(undone?.san, "e5")
        XCTAssertEqual(game.history.map(\.san), ["e4"])
        XCTAssertEqual(game.position.fen, "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")

        _ = game.undo()
        XCTAssertEqual(game.position.fen, startFEN)
        XCTAssertTrue(game.history.isEmpty)
        XCTAssertNil(game.currentResult)
    }
}
