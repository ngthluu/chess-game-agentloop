// ChessEngine - pure-Swift chess model types and FEN serialization.

public enum ChessEngine {
    public static let version = "0.1.0"
}

public enum Color: String, CaseIterable, Sendable {
    case white
    case black

    public var opposite: Color {
        switch self {
        case .white: .black
        case .black: .white
        }
    }

    public var fenSymbol: Character {
        switch self {
        case .white: "w"
        case .black: "b"
        }
    }
}

public enum PieceType: String, CaseIterable, Sendable {
    case pawn
    case knight
    case bishop
    case rook
    case queen
    case king

    public var fenSymbol: Character {
        switch self {
        case .pawn: "p"
        case .knight: "n"
        case .bishop: "b"
        case .rook: "r"
        case .queen: "q"
        case .king: "k"
        }
    }

    public init?(fenSymbol: Character) {
        switch fenSymbol.lowercased().first {
        case "p": self = .pawn
        case "n": self = .knight
        case "b": self = .bishop
        case "r": self = .rook
        case "q": self = .queen
        case "k": self = .king
        default: return nil
        }
    }
}

public struct Piece: Equatable, Hashable, Sendable {
    public let color: Color
    public let type: PieceType

    public init(color: Color, type: PieceType) {
        self.color = color
        self.type = type
    }

    public var fenSymbol: Character {
        let symbol = type.fenSymbol
        return color == .white ? Character(symbol.uppercased()) : symbol
    }

    public init?(fenSymbol: Character) {
        guard let type = PieceType(fenSymbol: fenSymbol) else { return nil }
        let color: Color = fenSymbol.isUppercase ? .white : .black
        self.init(color: color, type: type)
    }
}

public struct Square: Equatable, Hashable, Comparable, Sendable {
    public let index: Int

    public init(index: Int) {
        precondition((0..<64).contains(index), "Square index must be 0...63")
        self.index = index
    }

    public init(file: Int, rank: Int) {
        precondition((0..<8).contains(file), "File must be 0...7")
        precondition((1...8).contains(rank), "Rank must be 1...8")
        self.index = (rank - 1) * 8 + file
    }

    public init?(algebraic: String) {
        guard algebraic.count == 2 else { return nil }
        let characters = Array(algebraic)
        guard let fileScalar = characters[0].unicodeScalars.first,
              let rank = characters[1].wholeNumberValue else {
            return nil
        }

        let file = Int(fileScalar.value) - Int(UnicodeScalar("a").value)
        guard (0..<8).contains(file), (1...8).contains(rank) else { return nil }
        self.init(file: file, rank: rank)
    }

    public var file: Int { index % 8 }
    public var rank: Int { (index / 8) + 1 }

    public var algebraic: String {
        let fileScalar = UnicodeScalar(Int(UnicodeScalar("a").value) + file)!
        return "\(Character(fileScalar))\(rank)"
    }

    public static func < (lhs: Square, rhs: Square) -> Bool {
        lhs.index < rhs.index
    }
}

public struct Move: Equatable, Hashable, Sendable {
    public struct Flags: OptionSet, Hashable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let capture = Flags(rawValue: 1 << 0)
        public static let enPassant = Flags(rawValue: 1 << 1)
        public static let castleKingSide = Flags(rawValue: 1 << 2)
        public static let castleQueenSide = Flags(rawValue: 1 << 3)
        public static let promotion = Flags(rawValue: 1 << 4)
    }

    public let from: Square
    public let to: Square
    public let promotion: PieceType?
    public let flags: Flags

    public init(from: Square, to: Square, promotion: PieceType? = nil, flags: Flags = []) {
        self.from = from
        self.to = to
        self.promotion = promotion
        self.flags = flags
    }
}

public struct CastlingRights: OptionSet, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let whiteKingSide = CastlingRights(rawValue: 1 << 0)
    public static let whiteQueenSide = CastlingRights(rawValue: 1 << 1)
    public static let blackKingSide = CastlingRights(rawValue: 1 << 2)
    public static let blackQueenSide = CastlingRights(rawValue: 1 << 3)
    public static let all: CastlingRights = [
        .whiteKingSide,
        .whiteQueenSide,
        .blackKingSide,
        .blackQueenSide,
    ]

    public var fenString: String {
        if isEmpty { return "-" }

        var result = ""
        if contains(.whiteKingSide) { result.append("K") }
        if contains(.whiteQueenSide) { result.append("Q") }
        if contains(.blackKingSide) { result.append("k") }
        if contains(.blackQueenSide) { result.append("q") }
        return result
    }

    public init?(fenString: String) {
        if fenString == "-" {
            self = []
            return
        }

        var rights: CastlingRights = []
        var seen = Set<Character>()
        for character in fenString {
            guard seen.insert(character).inserted else { return nil }
            switch character {
            case "K": rights.insert(.whiteKingSide)
            case "Q": rights.insert(.whiteQueenSide)
            case "k": rights.insert(.blackKingSide)
            case "q": rights.insert(.blackQueenSide)
            default: return nil
            }
        }
        self = rights
    }
}

public struct Board: Equatable, Sendable {
    private var mailbox: [Piece?]

    public init() {
        self.mailbox = Array(repeating: nil, count: 64)
    }

    public init(mailbox: [Piece?]) {
        precondition(mailbox.count == 64, "Board mailbox must contain 64 squares")
        self.mailbox = mailbox
    }

    public subscript(_ square: Square) -> Piece? {
        get { mailbox[square.index] }
        set { mailbox[square.index] = newValue }
    }

    public func piece(at square: Square) -> Piece? {
        self[square]
    }

    public var squares: [Piece?] {
        mailbox
    }
}

public enum FENError: Error, Equatable, CustomStringConvertible {
    case invalidFieldCount
    case invalidPiecePlacement(String)
    case invalidSideToMove(String)
    case invalidCastlingRights(String)
    case invalidEnPassantTarget(String)
    case invalidHalfmoveClock(String)
    case invalidFullmoveNumber(String)

    public var description: String {
        switch self {
        case .invalidFieldCount:
            "FEN must contain exactly 6 fields"
        case .invalidPiecePlacement(let value):
            "Invalid FEN piece placement: \(value)"
        case .invalidSideToMove(let value):
            "Invalid FEN side to move: \(value)"
        case .invalidCastlingRights(let value):
            "Invalid FEN castling rights: \(value)"
        case .invalidEnPassantTarget(let value):
            "Invalid FEN en-passant target: \(value)"
        case .invalidHalfmoveClock(let value):
            "Invalid FEN halfmove clock: \(value)"
        case .invalidFullmoveNumber(let value):
            "Invalid FEN fullmove number: \(value)"
        }
    }
}

public struct Position: Equatable, Sendable {
    public static let startFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

    public var board: Board
    public var sideToMove: Color
    public var castlingRights: CastlingRights
    public var enPassantTarget: Square?
    public var halfmoveClock: Int
    public var fullmoveNumber: Int

    public init(
        board: Board = Board(),
        sideToMove: Color = .white,
        castlingRights: CastlingRights = [],
        enPassantTarget: Square? = nil,
        halfmoveClock: Int = 0,
        fullmoveNumber: Int = 1
    ) {
        self.board = board
        self.sideToMove = sideToMove
        self.castlingRights = castlingRights
        self.enPassantTarget = enPassantTarget
        self.halfmoveClock = halfmoveClock
        self.fullmoveNumber = fullmoveNumber
    }

    public static var start: Position {
        try! Position(fen: startFEN)
    }

    public init(fen: String) throws {
        let fields = fen.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard fields.count == 6 else { throw FENError.invalidFieldCount }

        self.board = try Self.parsePiecePlacement(fields[0])

        switch fields[1] {
        case "w": self.sideToMove = .white
        case "b": self.sideToMove = .black
        default: throw FENError.invalidSideToMove(fields[1])
        }

        guard let castlingRights = CastlingRights(fenString: fields[2]) else {
            throw FENError.invalidCastlingRights(fields[2])
        }
        self.castlingRights = castlingRights

        if fields[3] == "-" {
            self.enPassantTarget = nil
        } else if let square = Square(algebraic: fields[3]), square.rank == 3 || square.rank == 6 {
            self.enPassantTarget = square
        } else {
            throw FENError.invalidEnPassantTarget(fields[3])
        }

        guard let halfmoveClock = Int(fields[4]), halfmoveClock >= 0 else {
            throw FENError.invalidHalfmoveClock(fields[4])
        }
        self.halfmoveClock = halfmoveClock

        guard let fullmoveNumber = Int(fields[5]), fullmoveNumber >= 1 else {
            throw FENError.invalidFullmoveNumber(fields[5])
        }
        self.fullmoveNumber = fullmoveNumber
    }

    public func piece(at square: Square) -> Piece? {
        board.piece(at: square)
    }

    public subscript(_ square: Square) -> Piece? {
        get { board[square] }
        set { board[square] = newValue }
    }

    public var fen: String {
        [
            piecePlacementFEN,
            String(sideToMove.fenSymbol),
            castlingRights.fenString,
            enPassantTarget?.algebraic ?? "-",
            String(halfmoveClock),
            String(fullmoveNumber),
        ].joined(separator: " ")
    }

    private var piecePlacementFEN: String {
        var ranks: [String] = []

        for rank in stride(from: 8, through: 1, by: -1) {
            var rankText = ""
            var emptyCount = 0

            for file in 0..<8 {
                let square = Square(file: file, rank: rank)
                if let piece = board[square] {
                    if emptyCount > 0 {
                        rankText.append(String(emptyCount))
                        emptyCount = 0
                    }
                    rankText.append(piece.fenSymbol)
                } else {
                    emptyCount += 1
                }
            }

            if emptyCount > 0 {
                rankText.append(String(emptyCount))
            }
            ranks.append(rankText)
        }

        return ranks.joined(separator: "/")
    }

    private static func parsePiecePlacement(_ field: String) throws -> Board {
        let rankFields = field.split(separator: "/", omittingEmptySubsequences: false)
        guard rankFields.count == 8 else {
            throw FENError.invalidPiecePlacement(field)
        }

        var board = Board()

        for (rankOffset, rankField) in rankFields.enumerated() {
            let rank = 8 - rankOffset
            var file = 0

            for character in rankField {
                if let digit = character.wholeNumberValue {
                    guard (1...8).contains(digit), file + digit <= 8 else {
                        throw FENError.invalidPiecePlacement(field)
                    }
                    file += digit
                } else if let piece = Piece(fenSymbol: character) {
                    guard file < 8 else {
                        throw FENError.invalidPiecePlacement(field)
                    }
                    board[Square(file: file, rank: rank)] = piece
                    file += 1
                } else {
                    throw FENError.invalidPiecePlacement(field)
                }
            }

            guard file == 8 else {
                throw FENError.invalidPiecePlacement(field)
            }
        }

        return board
    }
}
