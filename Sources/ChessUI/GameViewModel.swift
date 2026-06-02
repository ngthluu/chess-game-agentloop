import ChessEngine
import Observation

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

    public init(
        position: Position = .start,
        isBoardFlipped: Bool = false,
        difficulty: Int = 5,
        sideToPlay: Color = .white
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

        apply(move)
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
        position = .start
        moveHistory = []
        lastMove = nil
        pendingPromotion = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = Self.status(for: position)
        refreshDerivedState()
    }

    public func resign() {
        guard gameStatus.isActive else { return }
        gameStatus = .resigned(by: position.sideToMove)
        pendingPromotion = nil
        clearSelection()
    }

    public func flip() {
        isBoardFlipped.toggle()
    }

    public func undo() {
        guard let lastRecord = moveHistory.popLast() else { return }
        position = lastRecord.positionBefore
        lastMove = moveHistory.last?.move
        pendingPromotion = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = Self.status(for: position)
        refreshDerivedState()
    }

    public func setDifficulty(_ difficulty: Int) {
        self.difficulty = Self.normalizedDifficulty(difficulty)
    }

    public func setSide(_ side: Color) {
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
        min(0.94, max(0.06, 0.5 + Double(materialDiff) / 24.0))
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

        apply(matchingMoves[0])
        return true
    }

    private func apply(_ move: Move) {
        let positionBefore = position
        let san = positionBefore.san(for: move)
        let capturedPiece = Self.capturedPiece(for: move, in: positionBefore)
        let positionAfter = positionBefore.applying(move)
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
        pendingPromotion = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
        gameStatus = Self.status(for: position)
        refreshDerivedState()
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
