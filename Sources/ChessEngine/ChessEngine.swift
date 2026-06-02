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

    public var uci: String {
        var result = from.algebraic + to.algebraic
        if let promotion {
            result.append(promotion.uciPromotionSymbol)
        }
        return result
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

public enum GameResult: Equatable, Sendable {
    case checkmate(winner: Color)
    case stalemate
    case insufficientMaterial
    case fiftyMoveRule
    case threefoldRepetition

    public var pgnMarker: String {
        switch self {
        case .checkmate(let winner):
            winner == .white ? "1-0" : "0-1"
        case .stalemate, .insufficientMaterial, .fiftyMoveRule, .threefoldRepetition:
            "1/2-1/2"
        }
    }
}

public struct GameState: Equatable, Sendable {
    public let position: Position
    public let legalMoves: [Move]
    public let isCheck: Bool
    public let result: GameResult?

    public init(position: Position, repetitionCount: Int = 1) {
        self.position = position
        self.legalMoves = position.legalMoves()
        self.isCheck = position.isKingInCheck(position.sideToMove)

        if legalMoves.isEmpty {
            self.result = isCheck ? .checkmate(winner: position.sideToMove.opposite) : .stalemate
        } else if position.hasInsufficientMaterial {
            self.result = .insufficientMaterial
        } else if position.halfmoveClock >= 100 {
            self.result = .fiftyMoveRule
        } else if repetitionCount >= 3 {
            self.result = .threefoldRepetition
        } else {
            self.result = nil
        }
    }
}

public struct MoveRecord: Equatable, Sendable {
    public let moveNumber: Int
    public let color: Color
    public let move: Move
    public let san: String
    public let positionBefore: Position
    public let positionAfter: Position

    public init(
        moveNumber: Int,
        color: Color,
        move: Move,
        san: String,
        positionBefore: Position,
        positionAfter: Position
    ) {
        self.moveNumber = moveNumber
        self.color = color
        self.move = move
        self.san = san
        self.positionBefore = positionBefore
        self.positionAfter = positionAfter
    }
}

public enum GameError: Error, Equatable, CustomStringConvertible {
    case illegalMove(String)
    case gameAlreadyOver(GameResult)

    public var description: String {
        switch self {
        case .illegalMove(let move):
            "Illegal move: \(move)"
        case .gameAlreadyOver(let result):
            "Game is already over: \(result)"
        }
    }
}

public struct Game: Equatable, Sendable {
    public private(set) var position: Position
    public private(set) var history: [MoveRecord]
    private var repetitionCounts: [String: Int]

    public init(position: Position = .start) {
        self.position = position
        self.history = []
        self.repetitionCounts = [position.repetitionKey: 1]
    }

    public var state: GameState {
        GameState(position: position, repetitionCount: repetitionCounts[position.repetitionKey, default: 0])
    }

    public var currentResult: GameResult? {
        state.result
    }

    public var moveHistory: [MoveRecord] {
        history
    }

    @discardableResult
    public mutating func apply(_ move: Move) throws -> MoveRecord {
        if let currentResult {
            throw GameError.gameAlreadyOver(currentResult)
        }

        guard let legalMove = position.canonicalLegalMove(matching: move) else {
            throw GameError.illegalMove(move.uci)
        }

        let before = position
        let san = before.san(for: legalMove)
        let after = before.applying(legalMove)
        let record = MoveRecord(
            moveNumber: before.fullmoveNumber,
            color: before.sideToMove,
            move: legalMove,
            san: san,
            positionBefore: before,
            positionAfter: after
        )

        position = after
        history.append(record)
        repetitionCounts[after.repetitionKey, default: 0] += 1

        return record
    }

    @discardableResult
    public mutating func apply(uci: String) throws -> MoveRecord {
        if let currentResult {
            throw GameError.gameAlreadyOver(currentResult)
        }

        guard let move = position.move(uci: uci) else {
            throw GameError.illegalMove(uci)
        }
        return try apply(move)
    }

    @discardableResult
    public mutating func apply(san: String) throws -> MoveRecord {
        if let currentResult {
            throw GameError.gameAlreadyOver(currentResult)
        }

        guard let move = position.move(san: san) else {
            throw GameError.illegalMove(san)
        }
        return try apply(move)
    }

    @discardableResult
    public mutating func undo() -> MoveRecord? {
        guard let record = history.popLast() else { return nil }
        let key = position.repetitionKey
        if let count = repetitionCounts[key], count <= 1 {
            repetitionCounts.removeValue(forKey: key)
        } else {
            repetitionCounts[key] = repetitionCounts[key, default: 0] - 1
        }
        position = record.positionBefore
        return record
    }

    public var pgn: String {
        var tokens: [String] = []

        for record in history {
            if record.color == .white {
                tokens.append("\(record.moveNumber).")
            } else if tokens.isEmpty {
                tokens.append("\(record.moveNumber)...")
            }
            tokens.append(record.san)
        }

        tokens.append(currentResult?.pgnMarker ?? "*")
        return tokens.joined(separator: " ")
    }

    public func exportPGN() -> String {
        pgn
    }
}

public extension Position {
    func pseudoLegalMoves() -> [Move] {
        var moves: [Move] = []

        for index in 0..<64 {
            let square = Square(index: index)
            guard let piece = board[square], piece.color == sideToMove else { continue }

            switch piece.type {
            case .pawn:
                addPawnMoves(from: square, piece: piece, to: &moves)
            case .knight:
                addLeaperMoves(from: square, piece: piece, offsets: Self.knightOffsets, to: &moves)
            case .bishop:
                addSlidingMoves(from: square, piece: piece, directions: Self.bishopDirections, to: &moves)
            case .rook:
                addSlidingMoves(from: square, piece: piece, directions: Self.rookDirections, to: &moves)
            case .queen:
                addSlidingMoves(from: square, piece: piece, directions: Self.queenDirections, to: &moves)
            case .king:
                addLeaperMoves(from: square, piece: piece, offsets: Self.kingOffsets, to: &moves)
                addCastlingMoves(from: square, piece: piece, to: &moves)
            }
        }

        return moves
    }

    func legalMoves() -> [Move] {
        pseudoLegalMoves().filter { move in
            !applying(move).isKingInCheck(sideToMove)
        }
    }

    func applying(_ move: Move) -> Position {
        guard let movingPiece = board[move.from] else { return self }

        let capturedPiece = capturedPiece(for: move)
        let isPawnMove = movingPiece.type == .pawn
        let isCapture = capturedPiece != nil || isEnPassant(move, movingPiece: movingPiece)
        let isCastle = movingPiece.type == .king && abs(move.to.file - move.from.file) == 2

        var next = self
        next.board[move.from] = nil

        if isEnPassant(move, movingPiece: movingPiece) {
            next.board[Square(file: move.to.file, rank: move.from.rank)] = nil
        }

        if isCastle {
            next.moveCastlingRook(forKingMove: move)
        }

        let placedPiece: Piece
        if let promotion = move.promotion, movingPiece.type == .pawn {
            placedPiece = Piece(color: movingPiece.color, type: promotion)
        } else {
            placedPiece = movingPiece
        }
        next.board[move.to] = placedPiece

        next.castlingRights.removeRights(afterMoving: movingPiece, from: move.from)
        if let capturedPiece {
            next.castlingRights.removeRights(afterCapturing: capturedPiece, on: move.to)
        }

        if isPawnMove && abs(move.to.rank - move.from.rank) == 2 {
            let skippedRank = (move.from.rank + move.to.rank) / 2
            next.enPassantTarget = Square(file: move.from.file, rank: skippedRank)
        } else {
            next.enPassantTarget = nil
        }

        next.halfmoveClock = isPawnMove || isCapture ? 0 : halfmoveClock + 1
        if sideToMove == .black {
            next.fullmoveNumber += 1
        }
        next.sideToMove = sideToMove.opposite

        return next
    }

    func isKingInCheck(_ color: Color) -> Bool {
        guard let kingSquare = kingSquare(for: color) else { return false }
        return isSquare(kingSquare, attackedBy: color.opposite)
    }

    func perft(depth: Int) -> Int {
        precondition(depth >= 0, "Perft depth must be non-negative")
        if depth == 0 { return 1 }

        let moves = legalMoves()
        if depth == 1 { return moves.count }

        var nodes = 0
        for move in moves {
            nodes += applying(move).perft(depth: depth - 1)
        }
        return nodes
    }

    func move(uci: String) -> Move? {
        guard uci.count == 4 || uci.count == 5 else { return nil }
        let text = Array(uci.lowercased())
        guard let from = Square(algebraic: String(text[0...1])),
              let to = Square(algebraic: String(text[2...3])) else {
            return nil
        }

        let promotion: PieceType?
        if text.count == 5 {
            promotion = PieceType(uciPromotionSymbol: text[4])
            guard promotion != nil else { return nil }
        } else {
            promotion = nil
        }

        return legalMoves().first {
            $0.from == from && $0.to == to && $0.promotion == promotion
        }
    }

    func san(for move: Move) -> String {
        let legalMove = canonicalLegalMove(matching: move) ?? move
        guard let piece = board[legalMove.from] else { return legalMove.uci }

        let isCastle = piece.type == .king && abs(legalMove.to.file - legalMove.from.file) == 2
        var result = ""

        if isCastle {
            result = legalMove.to.file == 6 ? "O-O" : "O-O-O"
        } else {
            let isCapture = capturedPiece(for: legalMove) != nil || isEnPassant(legalMove, movingPiece: piece)

            if piece.type == .pawn {
                if isCapture {
                    result.append(Self.fileName(legalMove.from.file))
                }
            } else {
                result.append(piece.type.sanSymbol)
                result.append(disambiguation(for: legalMove, piece: piece))
            }

            if isCapture {
                result.append("x")
            }
            result.append(legalMove.to.algebraic)

            if let promotion = legalMove.promotion {
                result.append("=")
                result.append(promotion.sanSymbol)
            }
        }

        let next = applying(legalMove)
        if next.isKingInCheck(next.sideToMove) {
            result.append(next.legalMoves().isEmpty ? "#" : "+")
        }

        return result
    }

    func move(san: String) -> Move? {
        let normalized = Self.normalizedSAN(san)
        return legalMoves().first {
            Self.normalizedSAN(self.san(for: $0)) == normalized
        }
    }
}

private extension Position {
    static let knightOffsets = [
        (1, 2), (2, 1), (2, -1), (1, -2),
        (-1, -2), (-2, -1), (-2, 1), (-1, 2),
    ]

    static let kingOffsets = [
        (0, 1), (1, 1), (1, 0), (1, -1),
        (0, -1), (-1, -1), (-1, 0), (-1, 1),
    ]

    static let bishopDirections = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    static let rookDirections = [(0, 1), (1, 0), (0, -1), (-1, 0)]
    static let queenDirections = bishopDirections + rookDirections

    func addPawnMoves(from square: Square, piece: Piece, to moves: inout [Move]) {
        let direction = piece.color == .white ? 1 : -1
        let startRank = piece.color == .white ? 2 : 7
        let promotionRank = piece.color == .white ? 8 : 1

        if let oneStep = square.offset(file: 0, rank: direction), board[oneStep] == nil {
            addPawnAdvance(from: square, to: oneStep, promotionRank: promotionRank, moves: &moves)

            if square.rank == startRank,
               let twoStep = square.offset(file: 0, rank: direction * 2),
               board[twoStep] == nil {
                moves.append(Move(from: square, to: twoStep))
            }
        }

        for fileDelta in [-1, 1] {
            guard let target = square.offset(file: fileDelta, rank: direction) else { continue }

            if let targetPiece = board[target], targetPiece.color != piece.color {
                addPawnCapture(from: square, to: target, promotionRank: promotionRank, moves: &moves)
            } else if target == enPassantTarget {
                moves.append(Move(from: square, to: target, flags: [.capture, .enPassant]))
            }
        }
    }

    func addPawnAdvance(from: Square, to: Square, promotionRank: Int, moves: inout [Move]) {
        if to.rank == promotionRank {
            for promotion in PieceType.promotionTypes {
                moves.append(Move(from: from, to: to, promotion: promotion, flags: [.promotion]))
            }
        } else {
            moves.append(Move(from: from, to: to))
        }
    }

    func addPawnCapture(from: Square, to: Square, promotionRank: Int, moves: inout [Move]) {
        if to.rank == promotionRank {
            for promotion in PieceType.promotionTypes {
                moves.append(Move(from: from, to: to, promotion: promotion, flags: [.capture, .promotion]))
            }
        } else {
            moves.append(Move(from: from, to: to, flags: [.capture]))
        }
    }

    func addLeaperMoves(from square: Square, piece: Piece, offsets: [(Int, Int)], to moves: inout [Move]) {
        for offset in offsets {
            guard let target = square.offset(file: offset.0, rank: offset.1) else { continue }
            if let targetPiece = board[target] {
                if targetPiece.color != piece.color {
                    moves.append(Move(from: square, to: target, flags: [.capture]))
                }
            } else {
                moves.append(Move(from: square, to: target))
            }
        }
    }

    func addSlidingMoves(from square: Square, piece: Piece, directions: [(Int, Int)], to moves: inout [Move]) {
        for direction in directions {
            var current = square
            while let target = current.offset(file: direction.0, rank: direction.1) {
                if let targetPiece = board[target] {
                    if targetPiece.color != piece.color {
                        moves.append(Move(from: square, to: target, flags: [.capture]))
                    }
                    break
                }

                moves.append(Move(from: square, to: target))
                current = target
            }
        }
    }

    func addCastlingMoves(from square: Square, piece: Piece, to moves: inout [Move]) {
        guard piece.type == .king, !isKingInCheck(piece.color) else { return }

        switch piece.color {
        case .white:
            guard square == Square(file: 4, rank: 1) else { return }
            if canCastle(
                color: .white,
                right: .whiteKingSide,
                rookSquare: Square(file: 7, rank: 1),
                emptySquares: [Square(file: 5, rank: 1), Square(file: 6, rank: 1)],
                safeSquares: [Square(file: 5, rank: 1), Square(file: 6, rank: 1)]
            ) {
                moves.append(Move(from: square, to: Square(file: 6, rank: 1), flags: [.castleKingSide]))
            }
            if canCastle(
                color: .white,
                right: .whiteQueenSide,
                rookSquare: Square(file: 0, rank: 1),
                emptySquares: [Square(file: 1, rank: 1), Square(file: 2, rank: 1), Square(file: 3, rank: 1)],
                safeSquares: [Square(file: 3, rank: 1), Square(file: 2, rank: 1)]
            ) {
                moves.append(Move(from: square, to: Square(file: 2, rank: 1), flags: [.castleQueenSide]))
            }
        case .black:
            guard square == Square(file: 4, rank: 8) else { return }
            if canCastle(
                color: .black,
                right: .blackKingSide,
                rookSquare: Square(file: 7, rank: 8),
                emptySquares: [Square(file: 5, rank: 8), Square(file: 6, rank: 8)],
                safeSquares: [Square(file: 5, rank: 8), Square(file: 6, rank: 8)]
            ) {
                moves.append(Move(from: square, to: Square(file: 6, rank: 8), flags: [.castleKingSide]))
            }
            if canCastle(
                color: .black,
                right: .blackQueenSide,
                rookSquare: Square(file: 0, rank: 8),
                emptySquares: [Square(file: 1, rank: 8), Square(file: 2, rank: 8), Square(file: 3, rank: 8)],
                safeSquares: [Square(file: 3, rank: 8), Square(file: 2, rank: 8)]
            ) {
                moves.append(Move(from: square, to: Square(file: 2, rank: 8), flags: [.castleQueenSide]))
            }
        }
    }

    func canCastle(
        color: Color,
        right: CastlingRights,
        rookSquare: Square,
        emptySquares: [Square],
        safeSquares: [Square]
    ) -> Bool {
        guard castlingRights.contains(right),
              board[rookSquare] == Piece(color: color, type: .rook) else {
            return false
        }

        guard emptySquares.allSatisfy({ board[$0] == nil }) else { return false }
        return safeSquares.allSatisfy { !isSquare($0, attackedBy: color.opposite) }
    }

    func isSquare(_ square: Square, attackedBy attacker: Color) -> Bool {
        let pawnSourceRankDelta = attacker == .white ? -1 : 1
        for fileDelta in [-1, 1] {
            if let source = square.offset(file: fileDelta, rank: pawnSourceRankDelta),
               board[source] == Piece(color: attacker, type: .pawn) {
                return true
            }
        }

        for offset in Self.knightOffsets {
            if let source = square.offset(file: offset.0, rank: offset.1),
               board[source] == Piece(color: attacker, type: .knight) {
                return true
            }
        }

        for offset in Self.kingOffsets {
            if let source = square.offset(file: offset.0, rank: offset.1),
               board[source] == Piece(color: attacker, type: .king) {
                return true
            }
        }

        if isSquare(square, attackedBy: attacker, along: Self.bishopDirections, pieceTypes: [.bishop, .queen]) {
            return true
        }

        return isSquare(square, attackedBy: attacker, along: Self.rookDirections, pieceTypes: [.rook, .queen])
    }

    func isSquare(
        _ square: Square,
        attackedBy attacker: Color,
        along directions: [(Int, Int)],
        pieceTypes: Set<PieceType>
    ) -> Bool {
        for direction in directions {
            var current = square
            while let source = current.offset(file: direction.0, rank: direction.1) {
                if let piece = board[source] {
                    if piece.color == attacker && pieceTypes.contains(piece.type) {
                        return true
                    }
                    break
                }
                current = source
            }
        }
        return false
    }

    func kingSquare(for color: Color) -> Square? {
        for index in 0..<64 {
            let square = Square(index: index)
            if board[square] == Piece(color: color, type: .king) {
                return square
            }
        }
        return nil
    }

    func capturedPiece(for move: Move) -> Piece? {
        board[move.to]
    }

    func isEnPassant(_ move: Move, movingPiece: Piece) -> Bool {
        movingPiece.type == .pawn
            && move.to == enPassantTarget
            && move.from.file != move.to.file
            && board[move.to] == nil
    }

    mutating func moveCastlingRook(forKingMove move: Move) {
        let rank = move.from.rank
        if move.to.file == 6 {
            let rookFrom = Square(file: 7, rank: rank)
            let rookTo = Square(file: 5, rank: rank)
            board[rookTo] = board[rookFrom]
            board[rookFrom] = nil
        } else if move.to.file == 2 {
            let rookFrom = Square(file: 0, rank: rank)
            let rookTo = Square(file: 3, rank: rank)
            board[rookTo] = board[rookFrom]
            board[rookFrom] = nil
        }
    }

    func canonicalLegalMove(matching move: Move) -> Move? {
        legalMoves().first {
            $0.from == move.from && $0.to == move.to && $0.promotion == move.promotion
        }
    }

    func disambiguation(for move: Move, piece: Piece) -> String {
        let alternatives = legalMoves().filter {
            $0 != move
                && $0.to == move.to
                && $0.promotion == move.promotion
                && board[$0.from] == piece
        }

        guard !alternatives.isEmpty else { return "" }

        let hasSameFile = alternatives.contains { $0.from.file == move.from.file }
        let hasSameRank = alternatives.contains { $0.from.rank == move.from.rank }

        if !hasSameFile {
            return Self.fileName(move.from.file)
        }
        if !hasSameRank {
            return String(move.from.rank)
        }
        return Self.fileName(move.from.file) + String(move.from.rank)
    }

    static func fileName(_ file: Int) -> String {
        String(Character(UnicodeScalar(Int(UnicodeScalar("a").value) + file)!))
    }

    static func normalizedSAN(_ san: String) -> String {
        var text = String(san.drop(while: { $0.isWhitespace }).reversed().drop(while: { $0.isWhitespace }).reversed())
        text = String(text.map { $0 == "0" ? "O" : $0 })
        while let last = text.last, ["!", "?", "+", "#"].contains(last) {
            text.removeLast()
        }
        return text
    }
}

private extension Position {
    var repetitionKey: String {
        let fields = fen.split(separator: " ")
        return fields.prefix(4).joined(separator: " ")
    }

    var hasInsufficientMaterial: Bool {
        var minorPieces: [(type: PieceType, square: Square)] = []

        for index in 0..<64 {
            let square = Square(index: index)
            guard let piece = board[square] else { continue }

            switch piece.type {
            case .king:
                continue
            case .pawn, .rook, .queen:
                return false
            case .bishop, .knight:
                minorPieces.append((piece.type, square))
            }
        }

        if minorPieces.count <= 1 {
            return true
        }

        if minorPieces.allSatisfy({ $0.type == .bishop }) {
            let firstColor = minorPieces[0].square.isLightSquare
            return minorPieces.allSatisfy { $0.square.isLightSquare == firstColor }
        }

        return false
    }
}

private extension Square {
    func offset(file fileDelta: Int, rank rankDelta: Int) -> Square? {
        let newFile = file + fileDelta
        let newRank = rank + rankDelta
        guard (0..<8).contains(newFile), (1...8).contains(newRank) else { return nil }
        return Square(file: newFile, rank: newRank)
    }

    var isLightSquare: Bool {
        (file + rank) % 2 == 1
    }
}

private extension CastlingRights {
    mutating func removeRights(afterMoving piece: Piece, from square: Square) {
        if piece.type == .king {
            switch piece.color {
            case .white:
                remove([.whiteKingSide, .whiteQueenSide])
            case .black:
                remove([.blackKingSide, .blackQueenSide])
            }
        } else if piece.type == .rook {
            removeRightsForRookSquare(square)
        }
    }

    mutating func removeRights(afterCapturing piece: Piece, on square: Square) {
        guard piece.type == .rook else { return }
        removeRightsForRookSquare(square)
    }

    mutating func removeRightsForRookSquare(_ square: Square) {
        switch (square.file, square.rank) {
        case (0, 1):
            remove(.whiteQueenSide)
        case (7, 1):
            remove(.whiteKingSide)
        case (0, 8):
            remove(.blackQueenSide)
        case (7, 8):
            remove(.blackKingSide)
        default:
            break
        }
    }
}

private extension PieceType {
    static let promotionTypes: [PieceType] = [.queen, .rook, .bishop, .knight]

    var sanSymbol: String {
        switch self {
        case .pawn: ""
        case .knight: "N"
        case .bishop: "B"
        case .rook: "R"
        case .queen: "Q"
        case .king: "K"
        }
    }

    var uciPromotionSymbol: Character {
        switch self {
        case .queen: "q"
        case .rook: "r"
        case .bishop: "b"
        case .knight: "n"
        case .pawn, .king: " "
        }
    }

    init?(uciPromotionSymbol: Character) {
        switch uciPromotionSymbol {
        case "q": self = .queen
        case "r": self = .rook
        case "b": self = .bishop
        case "n": self = .knight
        default: return nil
        }
    }
}
