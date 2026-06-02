import ChessEngine
import Foundation
import Observation

@MainActor
@Observable
public final class GameViewModel {
    public var position: Position
    public var isBoardFlipped: Bool
    public private(set) var moveHistory: [GameMoveRecord]
    public private(set) var moveRows: [MoveListRow]
    public private(set) var capturedWhitePieces: [PieceType]
    public private(set) var capturedBlackPieces: [PieceType]
    public private(set) var materialDiff: Int
    public private(set) var gameStatus: GameStatus
    public private(set) var difficulty: Int
    public private(set) var sideToPlay: Color
    public private(set) var selectedSquare: Square?
    public private(set) var legalTargetSquares: [Square]
    public private(set) var lastMove: Move?
    public private(set) var checkSquare: Square?
    public private(set) var pendingPromotion: PendingPromotion?
    public private(set) var isEngineThinking: Bool
    public private(set) var engineErrorMessage: String?
    public private(set) var engineEvaluation: EngineEvaluation?
    public private(set) var lastMoveMetadata: MoveApplicationMetadata?
    public private(set) var lastMoveSoundEvent: MoveSoundEvent?

    @ObservationIgnored private let moveProvider: any MoveProvider
    @ObservationIgnored private var engineRequestGeneration = 0
    @ObservationIgnored private var moveEventSequence = 0

    public init(
        position: Position = .start,
        isBoardFlipped: Bool = false,
        difficulty: Int = 5,
        sideToPlay: Color = .white,
        moveProvider: any MoveProvider = LocalAIMoveProvider()
    ) {
        self.position = position
        self.isBoardFlipped = isBoardFlipped
        self.moveHistory = []
        self.moveRows = []
        self.capturedWhitePieces = []
        self.capturedBlackPieces = []
        self.materialDiff = 0
        self.gameStatus = .active
        self.difficulty = Self.normalizedDifficulty(difficulty)
        self.sideToPlay = sideToPlay
        self.legalTargetSquares = []
        self.selectedSquare = nil
        self.lastMove = nil
        self.pendingPromotion = nil
        self.isEngineThinking = false
        self.engineErrorMessage = nil
        self.engineEvaluation = nil
        self.lastMoveMetadata = nil
        self.lastMoveSoundEvent = nil
        self.moveProvider = moveProvider
        self.checkSquare = Self.checkedKingSquare(in: position)
        self.gameStatus = Self.status(for: position)
    }

    @discardableResult
    public func tapSquare(_ square: Square) -> Bool {
        guard gameStatus.isActive, pendingPromotion == nil else { return false }

        if let selectedSquare {
            if selectedSquare == square {
                clearSelection()
                return true
            }

            if attemptMove(from: selectedSquare, to: square) {
                return true
            }

            if canSelect(square) {
                select(square)
                return true
            }

            clearSelection()
            return false
        }

        guard canSelect(square) else { return false }
        select(square)
        return true
    }

    @discardableResult
    public func beginDrag(from square: Square) -> Bool {
        guard gameStatus.isActive, pendingPromotion == nil, canSelect(square) else { return false }
        select(square)
        return true
    }

    @discardableResult
    public func dropPiece(from source: Square, to target: Square) -> Bool {
        guard gameStatus.isActive, pendingPromotion == nil else { return false }
        guard selectedSquare == source || canSelect(source) else { return false }

        if selectedSquare != source {
            select(source)
        }

        return attemptMove(from: source, to: target)
    }

    public func cancelDrag() {
        clearSelection()
    }

    public func choosePromotion(_ promotion: PieceType) {
        guard gameStatus.isActive,
              let pendingPromotion,
              pendingPromotion.options.contains(promotion),
              let move = legalMoves(from: pendingPromotion.from).first(where: {
                  $0.to == pendingPromotion.to && $0.promotion == promotion
              }) else {
            return
        }

        applyHumanMove(move)
    }

    public func legalMoves(from square: Square) -> [Move] {
        guard gameStatus.isActive, position.piece(at: square)?.color == position.sideToMove else { return [] }
        return position.legalMoves()
            .filter { $0.from == square }
            .sorted { lhs, rhs in
                if lhs.to.index != rhs.to.index {
                    return lhs.to.index < rhs.to.index
                }
                return promotionSortValue(lhs.promotion) < promotionSortValue(rhs.promotion)
            }
    }

    public func newGame() {
        cancelEngineRequest()
        position = .start
        moveHistory = []
        lastMove = nil
        lastMoveMetadata = nil
        lastMoveSoundEvent = nil
        pendingPromotion = nil
        engineErrorMessage = nil
        engineEvaluation = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = Self.status(for: position)
        refreshDerivedState()
    }

    public func resign() {
        guard gameStatus.isActive else { return }
        cancelEngineRequest()
        gameStatus = .resigned(by: position.sideToMove)
        pendingPromotion = nil
        clearSelection()
    }

    public func flip() {
        isBoardFlipped.toggle()
    }

    public func undo() {
        guard let lastRecord = moveHistory.popLast() else { return }
        cancelEngineRequest()
        position = lastRecord.positionBefore
        lastMove = moveHistory.last?.move
        lastMoveMetadata = nil
        lastMoveSoundEvent = nil
        pendingPromotion = nil
        engineErrorMessage = nil
        engineEvaluation = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = Self.status(for: position)
        refreshDerivedState()
    }

    public func setDifficulty(_ difficulty: Int) {
        self.difficulty = Self.normalizedDifficulty(difficulty)
    }

    public func setSide(_ side: Color) {
        cancelEngineRequest()
        sideToPlay = side
        isBoardFlipped = side == .black
    }

    public var materialDiffText: String {
        if materialDiff == 0 {
            return "Equal"
        }
        return materialDiff > 0 ? "+\(materialDiff)" : "\(materialDiff)"
    }

    public var evalBarWhiteShare: Double {
        if let engineEvaluation {
            return Self.evalBarWhiteShare(for: engineEvaluation)
        }
        return min(0.94, max(0.06, 0.5 + Double(materialDiff) / 24.0))
    }

    public var sideChoices: [Color] {
        Color.allCases
    }

    private func select(_ square: Square) {
        selectedSquare = square
        legalTargetSquares = Array(Set(legalMoves(from: square).map(\.to))).sorted()
    }

    private func clearSelection() {
        selectedSquare = nil
        legalTargetSquares = []
    }

    private func canSelect(_ square: Square) -> Bool {
        position.piece(at: square)?.color == position.sideToMove
    }

    @discardableResult
    private func attemptMove(from source: Square, to target: Square) -> Bool {
        let matchingMoves = legalMoves(from: source).filter { $0.to == target }
        guard !matchingMoves.isEmpty else { return false }

        let promotionMoves = matchingMoves.filter { $0.promotion != nil }
        if !promotionMoves.isEmpty {
            pendingPromotion = PendingPromotion(
                from: source,
                to: target,
                color: position.sideToMove,
                options: promotionMoves
                    .compactMap(\.promotion)
                    .sorted(by: { promotionSortValue($0) < promotionSortValue($1) })
            )
            selectedSquare = source
            legalTargetSquares = [target]
            return true
        }

        applyHumanMove(matchingMoves[0])
        return true
    }

    private func applyHumanMove(_ move: Move) {
        cancelEngineRequest()
        engineErrorMessage = nil
        engineEvaluation = nil
        apply(move)
        scheduleEngineReplyIfNeeded()
    }

    private func apply(_ move: Move) {
        let positionBefore = position
        let san = positionBefore.san(for: move)
        let capturedPiece = Self.capturedPiece(for: move, in: positionBefore)
        let movingPiece = positionBefore.piece(at: move.from)
        let positionAfter = positionBefore.applying(move)
        let nextStatus = Self.status(for: positionAfter)
        let metadata = MoveApplicationMetadata(
            capturedPiece: capturedPiece,
            givesCheck: positionAfter.isKingInCheck(positionAfter.sideToMove),
            endsGame: !nextStatus.isActive,
            isCastle: Self.isCastle(move, movingPiece: movingPiece),
            isPromotion: move.promotion != nil || move.flags.contains(.promotion)
        )
        let moveNumber = positionBefore.sideToMove == .white
            ? positionBefore.fullmoveNumber
            : max(1, positionBefore.fullmoveNumber)

        moveHistory.append(
            GameMoveRecord(
                moveNumber: moveNumber,
                color: positionBefore.sideToMove,
                move: move,
                san: san,
                capturedPiece: capturedPiece,
                positionBefore: positionBefore,
                positionAfter: positionAfter
            )
        )
        position = positionAfter
        lastMove = move
        lastMoveMetadata = metadata
        moveEventSequence += 1
        lastMoveSoundEvent = MoveSoundEvent(
            sequence: moveEventSequence,
            sound: MoveSound.preferred(for: move, metadata: metadata)
        )
        pendingPromotion = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = nextStatus
        refreshDerivedState()
    }

    private func scheduleEngineReplyIfNeeded() {
        guard gameStatus.isActive, position.sideToMove == sideToPlay.opposite else { return }

        isEngineThinking = true
        engineErrorMessage = nil
        engineRequestGeneration += 1

        let requestGeneration = engineRequestGeneration
        let requestPosition = position
        let requestDifficulty = difficulty
        let provider = moveProvider

        Task { @MainActor [weak self, requestGeneration, requestPosition, requestDifficulty, provider] in
            do {
                let move = try await provider.bestMove(for: requestPosition, difficulty: requestDifficulty)
                let evaluation = await (provider as? any EngineEvaluatingMoveProvider)?.latestEvaluation()

                guard let self, self.engineRequestGeneration == requestGeneration else { return }
                guard self.gameStatus.isActive,
                      self.position == requestPosition,
                      self.position.sideToMove == self.sideToPlay.opposite else {
                    self.isEngineThinking = false
                    return
                }
                guard let legalMove = self.position.move(uci: move.uci) else {
                    self.engineErrorMessage = Self.userFacingMessage(
                        for: MoveProviderError.illegalEngineMove(move.uci)
                    )
                    self.isEngineThinking = false
                    return
                }

                self.engineEvaluation = evaluation
                self.apply(legalMove)
                self.isEngineThinking = false
            } catch {
                guard let self, self.engineRequestGeneration == requestGeneration else { return }
                self.engineErrorMessage = Self.userFacingMessage(for: error)
                self.isEngineThinking = false
            }
        }
    }

    private func cancelEngineRequest() {
        engineRequestGeneration += 1
        isEngineThinking = false
    }

    private func refreshDerivedState() {
        moveRows = Self.moveRows(from: moveHistory)
        capturedWhitePieces = moveHistory
            .compactMap(\.capturedPiece)
            .filter { $0.color == .white }
            .map(\.type)
            .sorted(by: pieceSort)
        capturedBlackPieces = moveHistory
            .compactMap(\.capturedPiece)
            .filter { $0.color == .black }
            .map(\.type)
            .sorted(by: pieceSort)
        materialDiff = capturedBlackPieces.reduce(0) { $0 + pieceValue($1) }
            - capturedWhitePieces.reduce(0) { $0 + pieceValue($1) }
    }

    private static func moveRows(from history: [GameMoveRecord]) -> [MoveListRow] {
        var rows: [MoveListRow] = []

        for record in history {
            if record.color == .white {
                rows.append(MoveListRow(number: record.moveNumber, whiteSAN: record.san, blackSAN: nil))
            } else if let index = rows.lastIndex(where: { $0.number == record.moveNumber }) {
                rows[index].blackSAN = record.san
            } else {
                rows.append(MoveListRow(number: record.moveNumber, whiteSAN: nil, blackSAN: record.san))
            }
        }

        return rows
    }

    private static func capturedPiece(for move: Move, in position: Position) -> Piece? {
        if let capturedPiece = position.piece(at: move.to) {
            return capturedPiece
        }

        guard let movingPiece = position.piece(at: move.from),
              movingPiece.type == .pawn,
              move.to == position.enPassantTarget,
              move.from.file != move.to.file else {
            return nil
        }

        return position.piece(at: Square(file: move.to.file, rank: move.from.rank))
    }

    private static func isCastle(_ move: Move, movingPiece: Piece?) -> Bool {
        move.flags.contains(.castleKingSide)
            || move.flags.contains(.castleQueenSide)
            || (movingPiece?.type == .king && abs(move.to.file - move.from.file) == 2)
    }

    private static func status(for position: Position) -> GameStatus {
        switch GameState(position: position).result {
        case .checkmate(let winner):
            .checkmate(winner: winner)
        case .stalemate:
            .draw("Stalemate")
        case .insufficientMaterial:
            .draw("Insufficient material")
        case .fiftyMoveRule:
            .draw("50-move rule")
        case .threefoldRepetition:
            .draw("Threefold repetition")
        case nil:
            .active
        }
    }

    private static func normalizedDifficulty(_ difficulty: Int) -> Int {
        min(10, max(1, difficulty))
    }

    private static func userFacingMessage(for error: Error) -> String {
        if let localizedError = error as? LocalizedError,
           let message = localizedError.errorDescription {
            return message
        }
        return "Engine error: \(error.localizedDescription)"
    }

    private static func evalBarWhiteShare(for evaluation: EngineEvaluation) -> Double {
        switch evaluation.score {
        case .centipawns(let score):
            let whiteScore = evaluation.perspective == .white ? score : -score
            return min(0.94, max(0.06, 0.5 + Double(whiteScore) / 1_600.0))
        case .mate(let moves):
            let winningPerspective = moves >= 0 ? evaluation.perspective : evaluation.perspective.opposite
            return winningPerspective == .white ? 0.94 : 0.06
        }
    }

    private static func checkedKingSquare(in position: Position) -> Square? {
        guard position.isKingInCheck(position.sideToMove) else { return nil }

        for index in 0..<64 {
            let square = Square(index: index)
            if position.piece(at: square) == Piece(color: position.sideToMove, type: .king) {
                return square
            }
        }

        return nil
    }
}

public struct GameMoveRecord: Equatable, Sendable {
    public let moveNumber: Int
    public let color: Color
    public let move: Move
    public let san: String
    public let capturedPiece: Piece?
    public let positionBefore: Position
    public let positionAfter: Position

    public init(
        moveNumber: Int,
        color: Color,
        move: Move,
        san: String,
        capturedPiece: Piece?,
        positionBefore: Position,
        positionAfter: Position
    ) {
        self.moveNumber = moveNumber
        self.color = color
        self.move = move
        self.san = san
        self.capturedPiece = capturedPiece
        self.positionBefore = positionBefore
        self.positionAfter = positionAfter
    }
}

public struct MoveListRow: Equatable, Sendable, Identifiable {
    public let number: Int
    public var whiteSAN: String?
    public var blackSAN: String?

    public var id: Int { number }

    public init(number: Int, whiteSAN: String?, blackSAN: String?) {
        self.number = number
        self.whiteSAN = whiteSAN
        self.blackSAN = blackSAN
    }
}

public enum GameStatus: Equatable, Sendable {
    case active
    case checkmate(winner: Color)
    case draw(String)
    case resigned(by: Color)

    public var isActive: Bool {
        if case .active = self {
            return true
        }
        return false
    }

    public var displayText: String {
        switch self {
        case .active:
            "Playing"
        case .checkmate(let winner):
            "\(winner.displayName) wins by checkmate"
        case .draw(let reason):
            "Draw: \(reason)"
        case .resigned(let color):
            "\(color.displayName) resigned"
        }
    }
}

public struct PendingPromotion: Equatable, Sendable {
    public let from: Square
    public let to: Square
    public let color: Color
    public let options: [PieceType]

    public init(from: Square, to: Square, color: Color, options: [PieceType]) {
        self.from = from
        self.to = to
        self.color = color
        self.options = options
    }
}

public extension Color {
    var displayName: String {
        switch self {
        case .white:
            "White"
        case .black:
            "Black"
        }
    }
}

public extension PieceType {
    var displaySymbol: String {
        switch self {
        case .pawn:
            "P"
        case .knight:
            "N"
        case .bishop:
            "B"
        case .rook:
            "R"
        case .queen:
            "Q"
        case .king:
            "K"
        }
    }
}

private func promotionSortValue(_ pieceType: PieceType?) -> Int {
    switch pieceType {
    case .queen:
        0
    case .rook:
        1
    case .bishop:
        2
    case .knight:
        3
    case .pawn:
        4
    case .king:
        5
    case nil:
        6
    }
}

private func pieceSort(_ lhs: PieceType, _ rhs: PieceType) -> Bool {
    pieceDisplayValue(lhs) > pieceDisplayValue(rhs)
}

private func pieceValue(_ pieceType: PieceType) -> Int {
    switch pieceType {
    case .pawn:
        1
    case .knight, .bishop:
        3
    case .rook:
        5
    case .queen:
        9
    case .king:
        0
    }
}

private func pieceDisplayValue(_ pieceType: PieceType) -> Int {
    switch pieceType {
    case .queen:
        6
    case .rook:
        5
    case .bishop:
        4
    case .knight:
        3
    case .pawn:
        2
    case .king:
        1
    }
}
