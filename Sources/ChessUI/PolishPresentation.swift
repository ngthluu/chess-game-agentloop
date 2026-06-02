import ChessEngine
import Foundation

public struct MoveApplicationMetadata: Equatable, Sendable {
    public let capturedPiece: Piece?
    public let givesCheck: Bool
    public let endsGame: Bool
    public let isCastle: Bool
    public let isPromotion: Bool

    public init(
        capturedPiece: Piece?,
        givesCheck: Bool,
        endsGame: Bool,
        isCastle: Bool,
        isPromotion: Bool
    ) {
        self.capturedPiece = capturedPiece
        self.givesCheck = givesCheck
        self.endsGame = endsGame
        self.isCastle = isCastle
        self.isPromotion = isPromotion
    }

    public var isCapture: Bool {
        capturedPiece != nil
    }
}

public enum MoveSound: String, CaseIterable, Equatable, Sendable {
    case move
    case capture
    case check
    case castle
    case promotion
    case gameEnd

    public static func preferred(for move: Move, metadata: MoveApplicationMetadata) -> MoveSound {
        if metadata.endsGame {
            return .gameEnd
        }
        if metadata.givesCheck {
            return .check
        }
        if metadata.isPromotion || move.promotion != nil {
            return .promotion
        }
        if metadata.isCastle {
            return .castle
        }
        if metadata.isCapture || move.flags.contains(.capture) || move.flags.contains(.enPassant) {
            return .capture
        }
        return .move
    }

    public static func `for`(
        move: Move,
        metadata: MoveApplicationMetadata,
        availableSounds: Set<MoveSound>
    ) -> MoveSound? {
        let preferredSound = preferred(for: move, metadata: metadata)
        return availableSounds.contains(preferredSound) ? preferredSound : nil
    }
}

public struct MoveSoundEvent: Equatable, Sendable {
    public let sequence: Int
    public let sound: MoveSound

    public init(sequence: Int, sound: MoveSound) {
        self.sequence = sequence
        self.sound = sound
    }
}

public struct GameOverPresentation: Equatable, Sendable, Identifiable {
    public enum Result: Equatable, Sendable {
        case win
        case loss
        case draw
    }

    public let id: String
    public let result: Result
    public let title: String
    public let subtitle: String
    public let reason: String
    public let rematchTitle: String

    public init(
        result: Result,
        title: String,
        subtitle: String,
        reason: String,
        rematchTitle: String = "Rematch"
    ) {
        self.id = "\(result)-\(reason)-\(subtitle)"
        self.result = result
        self.title = title
        self.subtitle = subtitle
        self.reason = reason
        self.rematchTitle = rematchTitle
    }

    public static func make(for gameStatus: GameStatus, humanSide: Color) -> GameOverPresentation? {
        switch gameStatus {
        case .active:
            return nil
        case .checkmate(let winner):
            let result: Result = winner == humanSide ? .win : .loss
            return GameOverPresentation(
                result: result,
                title: result == .win ? "You Win" : "You Lose",
                subtitle: "\(winner.displayName) wins by checkmate",
                reason: "Checkmate"
            )
        case .draw(let reason):
            return GameOverPresentation(
                result: .draw,
                title: "Draw",
                subtitle: reason,
                reason: reason
            )
        case .resigned(let color):
            let winner = color.opposite
            let result: Result = winner == humanSide ? .win : .loss
            return GameOverPresentation(
                result: result,
                title: result == .win ? "You Win" : "You Lose",
                subtitle: "\(color.displayName) resigned",
                reason: "Resignation"
            )
        }
    }
}

public struct PromotionSheetPresentation: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    public let color: Color
    public let options: [PieceType]

    public init(title: String, subtitle: String, color: Color, options: [PieceType]) {
        self.title = title
        self.subtitle = subtitle
        self.color = color
        self.options = options
    }

    public static func make(for pendingPromotion: PendingPromotion?) -> PromotionSheetPresentation? {
        guard let pendingPromotion else { return nil }
        return PromotionSheetPresentation(
            title: "Choose promotion",
            subtitle: "\(pendingPromotion.to.algebraic.uppercased()) pawn promotion",
            color: pendingPromotion.color,
            options: pendingPromotion.options
        )
    }
}
