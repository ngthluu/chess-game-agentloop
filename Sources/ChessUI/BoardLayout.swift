import ChessEngine

public struct BoardPoint: Equatable, Hashable, Sendable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        precondition((0..<8).contains(row), "Board row must be 0...7")
        precondition((0..<8).contains(column), "Board column must be 0...7")
        self.row = row
        self.column = column
    }
}

public enum BoardLayout {
    public static func point(for square: Square, isFlipped: Bool) -> BoardPoint {
        if isFlipped {
            BoardPoint(row: square.rank - 1, column: 7 - square.file)
        } else {
            BoardPoint(row: 8 - square.rank, column: square.file)
        }
    }

    public static func square(at point: BoardPoint, isFlipped: Bool) -> Square {
        if isFlipped {
            Square(file: 7 - point.column, rank: point.row + 1)
        } else {
            Square(file: point.column, rank: 8 - point.row)
        }
    }

    public static func rankLabel(forRow row: Int, isFlipped: Bool) -> String {
        precondition((0..<8).contains(row), "Board row must be 0...7")
        return isFlipped ? String(row + 1) : String(8 - row)
    }

    public static func fileLabel(forColumn column: Int, isFlipped: Bool) -> String {
        precondition((0..<8).contains(column), "Board column must be 0...7")
        let file = isFlipped ? 7 - column : column
        let scalar = UnicodeScalar(Int(UnicodeScalar("a").value) + file)!
        return String(Character(scalar))
    }

    public static func isLightSquare(_ square: Square) -> Bool {
        (square.file + square.rank) % 2 == 0
    }
}
