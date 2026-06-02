import ChessAI
import ChessEngine
import Foundation

public protocol MoveProvider: Sendable {
    func bestMove(for position: Position, difficulty: Int) async throws -> Move
}

public enum MoveProviderError: Error, Equatable, LocalizedError, Sendable {
    case offlineEngineUnavailable
    case illegalEngineMove(String)

    public var errorDescription: String? {
        switch self {
        case .offlineEngineUnavailable:
            "Offline engine unavailable. Bundle or install the local Stockfish binary to play against AI."
        case .illegalEngineMove(let move):
            "The local engine returned an illegal move: \(move)."
        }
    }
}

public struct LocalAIMoveProvider: MoveProvider {
    private let makePlayer: @Sendable () throws -> AIPlayer

    public init(makePlayer: @escaping @Sendable () throws -> AIPlayer = {
        try AIPlayer.makeLocalEnginePlayer()
    }) {
        self.makePlayer = makePlayer
    }

    public func bestMove(for position: Position, difficulty: Int) async throws -> Move {
        do {
            return try await makePlayer().bestMove(for: position, difficultyLevel: difficulty)
        } catch UCIEngineError.engineNotFound {
            throw MoveProviderError.offlineEngineUnavailable
        }
    }
}

public struct EngineEvaluation: Equatable, Sendable {
    public enum Score: Equatable, Sendable {
        case centipawns(Int)
        case mate(Int)
    }

    public let score: Score
    public let perspective: Color

    public init(score: Score, perspective: Color) {
        self.score = score
        self.perspective = perspective
    }
}

public protocol EngineEvaluatingMoveProvider: MoveProvider {
    func latestEvaluation() async -> EngineEvaluation?
}
