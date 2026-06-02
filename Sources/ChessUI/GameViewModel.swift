import ChessEngine
import Observation

@Observable
public final class GameViewModel {
    public var position: Position
    public var isBoardFlipped: Bool
    public private(set) var selectedSquare: Square?
    public private(set) var legalTargetSquares: [Square]
    public private(set) var lastMove: Move?
    public private(set) var checkSquare: Square?
    public private(set) var pendingPromotion: PendingPromotion?

    public init(position: Position = .start, isBoardFlipped: Bool = false) {
        self.position = position
        self.isBoardFlipped = isBoardFlipped
        self.legalTargetSquares = []
        self.checkSquare = Self.checkedKingSquare(in: position)
    }

    @discardableResult
    public func tapSquare(_ square: Square) -> Bool {
        guard pendingPromotion == nil else { return false }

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
        guard pendingPromotion == nil, canSelect(square) else { return false }
        select(square)
        return true
    }

    @discardableResult
    public func dropPiece(from source: Square, to target: Square) -> Bool {
        guard pendingPromotion == nil else { return false }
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
        guard let pendingPromotion,
              pendingPromotion.options.contains(promotion),
              let move = legalMoves(from: pendingPromotion.from).first(where: {
                  $0.to == pendingPromotion.to && $0.promotion == promotion
              }) else {
            return
        }

        apply(move)
    }

    public func legalMoves(from square: Square) -> [Move] {
        guard position.piece(at: square)?.color == position.sideToMove else { return [] }
        return position.legalMoves()
            .filter { $0.from == square }
            .sorted { lhs, rhs in
                if lhs.to.index != rhs.to.index {
                    return lhs.to.index < rhs.to.index
                }
                return promotionSortValue(lhs.promotion) < promotionSortValue(rhs.promotion)
            }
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
        position = position.applying(move)
        lastMove = move
        pendingPromotion = nil
        clearSelection()
        checkSquare = Self.checkedKingSquare(in: position)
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
