import ChessEngine
import XCTest
@testable import ChessUI

@MainActor
final class GameViewModelAITests: XCTestCase {
    func testHumanMoveRequestsEngineReplyForPositionAndDifficulty() async throws {
        let provider = ScriptedMoveProvider { position, _ in
            try XCTUnwrap(position.move(uci: "e7e5"))
        }
        let viewModel = GameViewModel(difficulty: 8, moveProvider: provider)

        play("e2", "e4", in: viewModel)

        let request = try await provider.waitForRequest()
        let expectedPosition = Position.start.applying(try XCTUnwrap(Position.start.move(uci: "e2e4")))
        XCTAssertEqual(request.position.fen, expectedPosition.fen)
        XCTAssertEqual(request.difficulty, 8)

        await waitUntil { viewModel.moveHistory.count == 2 }
        XCTAssertEqual(viewModel.moveHistory.map(\.move.uci), ["e2e4", "e7e5"])
        XCTAssertEqual(viewModel.position.sideToMove, .white)
        XCTAssertFalse(viewModel.isEngineThinking)
    }

    func testNoEngineRequestAfterHumanMoveEndsGame() async throws {
        let provider = ScriptedMoveProvider { position, _ in
            try XCTUnwrap(position.legalMoves().first)
        }
        let position = try Position(fen: "7k/5Q2/6K1/8/8/8/8/8 w - - 0 1")
        let viewModel = GameViewModel(position: position, moveProvider: provider)

        play("f7", "h7", in: viewModel)

        await waitBriefly()
        let requestCount = await provider.requestCount()
        XCTAssertEqual(requestCount, 0)
        XCTAssertFalse(viewModel.gameStatus.isActive)
        XCTAssertFalse(viewModel.isEngineThinking)
    }

    func testProviderErrorIsSurfacedWithoutCrashing() async throws {
        let provider = ScriptedMoveProvider { _, _ in
            throw ScriptedMoveProviderError.scriptedFailure
        }
        let viewModel = GameViewModel(moveProvider: provider)

        play("e2", "e4", in: viewModel)

        _ = try await provider.waitForRequest()
        await waitUntil { viewModel.engineErrorMessage != nil }
        XCTAssertEqual(viewModel.moveHistory.map(\.move.uci), ["e2e4"])
        XCTAssertEqual(viewModel.engineErrorMessage, "Scripted engine failure.")
        XCTAssertFalse(viewModel.isEngineThinking)
    }

    private func play(
        _ from: String,
        _ to: String,
        in viewModel: GameViewModel,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard let fromSquare = Square(algebraic: from), let toSquare = Square(algebraic: to) else {
            XCTFail("Invalid square", file: file, line: line)
            return
        }

        XCTAssertTrue(viewModel.tapSquare(fromSquare), file: file, line: line)
        XCTAssertTrue(viewModel.tapSquare(toSquare), file: file, line: line)
    }
}

struct InertMoveProvider: MoveProvider {
    func bestMove(for position: Position, difficulty: Int) async throws -> Move {
        throw ScriptedMoveProviderError.scriptedFailure
    }
}

private struct EngineRequest: Equatable, Sendable {
    let position: Position
    let difficulty: Int
}

private enum ScriptedMoveProviderError: Error, LocalizedError {
    case scriptedFailure

    var errorDescription: String? {
        "Scripted engine failure."
    }
}

private actor ScriptedMoveProvider: MoveProvider {
    private let reply: @Sendable (Position, Int) async throws -> Move
    private var requests: [EngineRequest] = []

    init(reply: @escaping @Sendable (Position, Int) async throws -> Move) {
        self.reply = reply
    }

    func bestMove(for position: Position, difficulty: Int) async throws -> Move {
        requests.append(EngineRequest(position: position, difficulty: difficulty))
        return try await reply(position, difficulty)
    }

    func requestCount() -> Int {
        requests.count
    }

    func waitForRequest(
        timeoutNanoseconds: UInt64 = 1_000_000_000,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws -> EngineRequest {
        let deadline = ContinuousClock.now.advanced(by: .nanoseconds(Int(timeoutNanoseconds)))
        while ContinuousClock.now < deadline {
            if let request = requests.first {
                return request
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Timed out waiting for engine request", file: file, line: line)
        throw ScriptedMoveProviderError.scriptedFailure
    }
}

@MainActor
private func waitUntil(
    timeoutNanoseconds: UInt64 = 1_000_000_000,
    file: StaticString = #filePath,
    line: UInt = #line,
    _ condition: () -> Bool
) async {
    let deadline = ContinuousClock.now.advanced(by: .nanoseconds(Int(timeoutNanoseconds)))
    while ContinuousClock.now < deadline {
        if condition() {
            return
        }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    XCTFail("Timed out waiting for condition", file: file, line: line)
}

private func waitBriefly() async {
    try? await Task.sleep(nanoseconds: 100_000_000)
}
