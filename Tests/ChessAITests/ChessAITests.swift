import XCTest
import ChessEngine
@testable import ChessAI

final class ChessAITests: XCTestCase {
    func testUCIEngineHandshakePositionAndBestMoveWithMockTransport() async throws {
        let transport = ScriptedUCITransport(responses: [
            "id name Scriptfish 1.0",
            "id author Test Harness",
            "option name Skill Level type spin default 20 min 0 max 20",
            "option name UCI_LimitStrength type check default false",
            "option name Style type combo default Normal var Solid var Normal var Risky",
            "uciok",
            "readyok",
            "info depth 12 seldepth 18 score cp 34 nodes 1500 nps 300000 time 5 pv e2e4 e7e5 g1f3",
            "bestmove e2e4 ponder e7e5",
        ])
        let engine = UCIEngine(transport: transport)

        let handshake = try await engine.uci()
        XCTAssertEqual(handshake.identity.name, "Scriptfish 1.0")
        XCTAssertEqual(handshake.identity.author, "Test Harness")
        XCTAssertEqual(handshake.options["Skill Level"], UCIOption(
            name: "Skill Level",
            type: "spin",
            defaultValue: "20",
            min: 0,
            max: 20
        ))
        XCTAssertEqual(handshake.options["UCI_LimitStrength"]?.type, "check")
        XCTAssertEqual(handshake.options["UCI_LimitStrength"]?.defaultValue, "false")
        XCTAssertEqual(handshake.options["Style"]?.vars, ["Solid", "Normal", "Risky"])
        let engineOptions = await engine.options
        XCTAssertEqual(engineOptions["Skill Level"]?.max, 20)

        try await engine.isReady()
        try await engine.setOption(name: "Skill Level", value: "5")
        try await engine.newGame()
        try await engine.position(.startpos(moves: ["e2e4", "e7e5"]))
        let result = try await engine.go(UCIGoCommand(depth: 12))

        XCTAssertEqual(result.infos.count, 1)
        XCTAssertEqual(result.infos[0].depth, 12)
        XCTAssertEqual(result.infos[0].seldepth, 18)
        XCTAssertEqual(result.infos[0].score, UCIScore(kind: .centipawns(34)))
        XCTAssertEqual(result.infos[0].nodes, 1500)
        XCTAssertEqual(result.infos[0].nps, 300000)
        XCTAssertEqual(result.infos[0].timeMilliseconds, 5)
        XCTAssertEqual(result.infos[0].pv, ["e2e4", "e7e5", "g1f3"])
        XCTAssertEqual(result.bestMove.moveText, "e2e4")
        XCTAssertEqual(result.bestMove.move, Move(
            from: Square(algebraic: "e2")!,
            to: Square(algebraic: "e4")!
        ))
        XCTAssertEqual(result.bestMove.ponderText, "e7e5")
        XCTAssertEqual(result.bestMove.ponder, Move(
            from: Square(algebraic: "e7")!,
            to: Square(algebraic: "e5")!
        ))

        let sentLines = await transport.sentLines()
        XCTAssertEqual(sentLines, [
            "uci",
            "isready",
            "setoption name Skill Level value 5",
            "ucinewgame",
            "position startpos moves e2e4 e7e5",
            "go depth 12",
        ])
    }
}

private actor ScriptedUCITransport: UCIEngineTransport {
    private var responses: [String]
    private var sent: [String] = []
    private var startCount = 0

    init(responses: [String]) {
        self.responses = responses
    }

    func start() async throws {
        startCount += 1
    }

    func sendLine(_ line: String) async throws {
        sent.append(line)
    }

    func nextLine() async throws -> String? {
        guard !responses.isEmpty else { return nil }
        return responses.removeFirst()
    }

    func stop() async {}

    func sentLines() -> [String] {
        sent
    }
}
