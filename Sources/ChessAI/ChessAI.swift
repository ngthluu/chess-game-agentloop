// ChessAI - local UCI engine integration.

import ChessEngine
import Foundation

public enum ChessAI {
    public static let version = "0.0.1"
}

public protocol UCIEngineTransport: Sendable {
    func start() async throws
    func sendLine(_ line: String) async throws
    func nextLine() async throws -> String?
    func stop() async
}

public enum UCIEngineError: Error, Equatable, CustomStringConvertible {
    case engineNotFound
    case transportClosed
    case invalidBestMove(String)
    case invalidMove(String)

    public var description: String {
        switch self {
        case .engineNotFound:
            "No local UCI engine binary was found"
        case .transportClosed:
            "The UCI engine closed its output stream"
        case .invalidBestMove(let line):
            "Invalid bestmove line: \(line)"
        case .invalidMove(let value):
            "Invalid UCI move: \(value)"
        }
    }
}

public struct UCIEngineIdentity: Equatable, Sendable {
    public var name: String?
    public var author: String?

    public init(name: String? = nil, author: String? = nil) {
        self.name = name
        self.author = author
    }
}

public struct UCIOption: Equatable, Sendable {
    public let name: String
    public let type: String
    public let defaultValue: String?
    public let min: Int?
    public let max: Int?
    public let vars: [String]

    public init(
        name: String,
        type: String,
        defaultValue: String? = nil,
        min: Int? = nil,
        max: Int? = nil,
        vars: [String] = []
    ) {
        self.name = name
        self.type = type
        self.defaultValue = defaultValue
        self.min = min
        self.max = max
        self.vars = vars
    }
}

public struct UCIHandshake: Equatable, Sendable {
    public let identity: UCIEngineIdentity
    public let options: [String: UCIOption]

    public init(identity: UCIEngineIdentity, options: [String: UCIOption]) {
        self.identity = identity
        self.options = options
    }
}

public struct UCIScore: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case centipawns(Int)
        case mate(Int)
    }

    public let kind: Kind
    public let lowerbound: Bool
    public let upperbound: Bool

    public init(kind: Kind, lowerbound: Bool = false, upperbound: Bool = false) {
        self.kind = kind
        self.lowerbound = lowerbound
        self.upperbound = upperbound
    }
}

public struct UCIInfo: Equatable, Sendable {
    public let rawLine: String
    public var depth: Int?
    public var seldepth: Int?
    public var multipv: Int?
    public var score: UCIScore?
    public var nodes: Int?
    public var nps: Int?
    public var timeMilliseconds: Int?
    public var currmove: String?
    public var pv: [String]
    public var string: String?

    public init(rawLine: String) {
        self.rawLine = rawLine
        self.pv = []
    }
}

public struct UCIBestMove: Equatable, Sendable {
    public let move: Move?
    public let moveText: String?
    public let ponder: Move?
    public let ponderText: String?

    public init(move: Move?, moveText: String?, ponder: Move? = nil, ponderText: String? = nil) {
        self.move = move
        self.moveText = moveText
        self.ponder = ponder
        self.ponderText = ponderText
    }
}

public struct UCIGoResult: Equatable, Sendable {
    public let bestMove: UCIBestMove
    public let infos: [UCIInfo]

    public init(bestMove: UCIBestMove, infos: [UCIInfo]) {
        self.bestMove = bestMove
        self.infos = infos
    }
}

public struct UCIGoCommand: Equatable, Sendable {
    public var depth: Int?
    public var movetimeMilliseconds: Int?
    public var nodes: Int?
    public var infinite: Bool
    public var rawArguments: [String]

    public init(
        depth: Int? = nil,
        movetimeMilliseconds: Int? = nil,
        nodes: Int? = nil,
        infinite: Bool = false,
        rawArguments: [String] = []
    ) {
        self.depth = depth
        self.movetimeMilliseconds = movetimeMilliseconds
        self.nodes = nodes
        self.infinite = infinite
        self.rawArguments = rawArguments
    }

    public var arguments: [String] {
        var result: [String] = []
        if let depth {
            result += ["depth", String(depth)]
        }
        if let movetimeMilliseconds {
            result += ["movetime", String(movetimeMilliseconds)]
        }
        if let nodes {
            result += ["nodes", String(nodes)]
        }
        if infinite {
            result.append("infinite")
        }
        result += rawArguments
        return result
    }
}

public struct AIPlayer: Sendable {
    public struct Difficulty: Equatable, Sendable {
        public static let minimumLevel = 1
        public static let maximumLevel = 10
        public static let minimumElo = 1320
        public static let maximumElo = 3190

        public let level: Int
        public let elo: Int?

        public init(level: Int, elo: Int? = nil) {
            self.level = Self.clamp(level, minimum: Self.minimumLevel, maximum: Self.maximumLevel)
            self.elo = elo.map { Self.clamp($0, minimum: Self.minimumElo, maximum: Self.maximumElo) }
        }

        public init(elo: Int) {
            let clampedElo = Self.clamp(elo, minimum: Self.minimumElo, maximum: Self.maximumElo)
            self.level = Self.level(forElo: clampedElo)
            self.elo = clampedElo
        }

        public var profile: DifficultyProfile {
            var profile = Self.profiles[level - 1]
            if let elo {
                profile.elo = elo
                profile.limitStrength = true
            }
            return profile
        }

        private static let profiles: [DifficultyProfile] = [
            DifficultyProfile(level: 1, skillLevel: 0, limitStrength: true, elo: 1320, movetimeMilliseconds: 100),
            DifficultyProfile(level: 2, skillLevel: 2, limitStrength: true, elo: 1450, movetimeMilliseconds: 150),
            DifficultyProfile(level: 3, skillLevel: 4, limitStrength: true, elo: 1580, movetimeMilliseconds: 250),
            DifficultyProfile(level: 4, skillLevel: 6, limitStrength: true, elo: 1710, movetimeMilliseconds: 350),
            DifficultyProfile(level: 5, skillLevel: 8, limitStrength: true, elo: 1840, movetimeMilliseconds: 500),
            DifficultyProfile(level: 6, skillLevel: 10, limitStrength: true, elo: 1970, movetimeMilliseconds: 700),
            DifficultyProfile(level: 7, skillLevel: 12, limitStrength: true, elo: 2100, movetimeMilliseconds: 1_000),
            DifficultyProfile(level: 8, skillLevel: 15, limitStrength: true, elo: 2300, movetimeMilliseconds: 1_400),
            DifficultyProfile(level: 9, skillLevel: 18, limitStrength: true, elo: 2600, movetimeMilliseconds: 2_000),
            DifficultyProfile(level: 10, skillLevel: 20, limitStrength: false, elo: 3190, movetimeMilliseconds: 3_000),
        ]

        private static func clamp(_ value: Int, minimum: Int, maximum: Int) -> Int {
            min(max(value, minimum), maximum)
        }

        private static func level(forElo elo: Int) -> Int {
            profiles.min { lhs, rhs in
                abs(lhs.elo - elo) < abs(rhs.elo - elo)
            }?.level ?? maximumLevel
        }
    }

    public struct DifficultyProfile: Equatable, Sendable {
        public let level: Int
        public let skillLevel: Int
        public var limitStrength: Bool
        public var elo: Int
        public let movetimeMilliseconds: Int

        public init(
            level: Int,
            skillLevel: Int,
            limitStrength: Bool,
            elo: Int,
            movetimeMilliseconds: Int
        ) {
            self.level = level
            self.skillLevel = skillLevel
            self.limitStrength = limitStrength
            self.elo = elo
            self.movetimeMilliseconds = movetimeMilliseconds
        }
    }

    private let engine: UCIEngine

    public init(engine: UCIEngine) {
        self.engine = engine
    }

    public init(executableURL: URL, arguments: [String] = []) {
        self.engine = UCIEngine(executableURL: executableURL, arguments: arguments)
    }

    public static func makeLocalEnginePlayer(
        binaryNames: [String] = ["stockfish", "Stockfish"]
    ) throws -> AIPlayer {
        AIPlayer(engine: try UCIEngine.makeLocalEngine(binaryNames: binaryNames))
    }

    public func bestMove(
        for position: Position,
        difficultyLevel: Int
    ) async throws -> Move {
        try await bestMove(for: position, difficulty: Difficulty(level: difficultyLevel))
    }

    public func bestMove(
        for position: Position,
        difficulty: Difficulty
    ) async throws -> Move {
        let profile = difficulty.profile

        _ = try await engine.uci()
        try await engine.setOption(name: "Skill Level", value: String(profile.skillLevel))
        try await engine.setOption(name: "UCI_LimitStrength", value: profile.limitStrength ? "true" : "false")
        try await engine.setOption(name: "UCI_Elo", value: String(profile.elo))
        try await engine.isReady()
        try await engine.position(.fen(position.fen))

        let result = try await engine.go(UCIGoCommand(movetimeMilliseconds: profile.movetimeMilliseconds))
        guard let moveText = result.bestMove.moveText else {
            throw UCIEngineError.invalidBestMove("bestmove 0000")
        }
        guard let legalMove = position.move(uci: moveText) else {
            throw UCIEngineError.invalidMove(moveText)
        }

        return legalMove
    }
}

public enum UCIPosition: Equatable, Sendable {
    case startpos(moves: [String] = [])
    case fen(String, moves: [String] = [])

    public var command: String {
        switch self {
        case .startpos(let moves):
            return Self.appendMoves(to: "position startpos", moves: moves)
        case .fen(let fen, let moves):
            return Self.appendMoves(to: "position fen \(fen)", moves: moves)
        }
    }

    private static func appendMoves(to base: String, moves: [String]) -> String {
        guard !moves.isEmpty else { return base }
        return "\(base) moves \(moves.joined(separator: " "))"
    }
}

public actor UCIEngine {
    private let transport: any UCIEngineTransport
    private var didStart = false
    private var identityStorage = UCIEngineIdentity()
    private var optionsStorage: [String: UCIOption] = [:]

    public var identity: UCIEngineIdentity {
        identityStorage
    }

    public var options: [String: UCIOption] {
        optionsStorage
    }

    public init(transport: any UCIEngineTransport) {
        self.transport = transport
    }

    public init(executableURL: URL, arguments: [String] = []) {
        self.transport = ProcessUCITransport(executableURL: executableURL, arguments: arguments)
    }

    public static func makeLocalEngine(
        binaryNames: [String] = ["stockfish", "Stockfish"]
    ) throws -> UCIEngine {
        guard let executableURL = UCIEngineBinaryDiscovery.findExecutable(named: binaryNames) else {
            throw UCIEngineError.engineNotFound
        }
        return UCIEngine(executableURL: executableURL)
    }

    public func uci() async throws -> UCIHandshake {
        try await ensureStarted()
        try await transport.sendLine("uci")

        var identity = UCIEngineIdentity()
        var options: [String: UCIOption] = [:]

        while let line = try await transport.nextLine() {
            if line == "uciok" {
                identityStorage = identity
                optionsStorage = options
                return UCIHandshake(identity: identity, options: options)
            } else if line.hasPrefix("id name ") {
                identity.name = String(line.dropFirst("id name ".count))
            } else if line.hasPrefix("id author ") {
                identity.author = String(line.dropFirst("id author ".count))
            } else if let option = UCIParser.parseOption(line) {
                options[option.name] = option
            }
        }

        throw UCIEngineError.transportClosed
    }

    public func isReady() async throws {
        try await ensureStarted()
        try await transport.sendLine("isready")

        while let line = try await transport.nextLine() {
            if line == "readyok" {
                return
            }
        }

        throw UCIEngineError.transportClosed
    }

    public func newGame() async throws {
        try await ensureStarted()
        try await transport.sendLine("ucinewgame")
    }

    public func setOption(name: String, value: String? = nil) async throws {
        try await ensureStarted()
        var command = "setoption name \(name)"
        if let value {
            command += " value \(value)"
        }
        try await transport.sendLine(command)
    }

    public func position(_ position: UCIPosition) async throws {
        try await ensureStarted()
        try await transport.sendLine(position.command)
    }

    public func go(_ command: UCIGoCommand = UCIGoCommand()) async throws -> UCIGoResult {
        try await ensureStarted()
        let arguments = command.arguments
        let line = arguments.isEmpty ? "go" : "go \(arguments.joined(separator: " "))"
        try await transport.sendLine(line)

        var infos: [UCIInfo] = []
        while let engineLine = try await transport.nextLine() {
            if let info = UCIParser.parseInfo(engineLine) {
                infos.append(info)
            } else if engineLine.hasPrefix("bestmove ") {
                return UCIGoResult(
                    bestMove: try UCIParser.parseBestMove(engineLine),
                    infos: infos
                )
            }
        }

        throw UCIEngineError.transportClosed
    }

    public func stop() async {
        await transport.stop()
        didStart = false
    }

    private func ensureStarted() async throws {
        guard !didStart else { return }
        try await transport.start()
        didStart = true
    }
}

public final class ProcessUCITransport: UCIEngineTransport, @unchecked Sendable {
    private let executableURL: URL
    private let arguments: [String]
    private let lock = NSLock()
    private var process: Process?
    private var inputHandle: FileHandle?
    private var outputHandle: FileHandle?

    public init(executableURL: URL, arguments: [String] = []) {
        self.executableURL = executableURL
        self.arguments = arguments
    }

    public func start() async throws {
        try lock.withLock {
            guard process == nil else { return }

            let process = Process()
            let inputPipe = Pipe()
            let outputPipe = Pipe()
            process.executableURL = executableURL
            process.arguments = arguments
            process.standardInput = inputPipe
            process.standardOutput = outputPipe
            process.standardError = Pipe()

            try process.run()

            self.process = process
            self.inputHandle = inputPipe.fileHandleForWriting
            self.outputHandle = outputPipe.fileHandleForReading
        }
    }

    public func sendLine(_ line: String) async throws {
        let handle = try lock.withLock {
            guard let inputHandle else { throw UCIEngineError.transportClosed }
            return inputHandle
        }

        let data = Data("\(line)\n".utf8)
        handle.write(data)
    }

    public func nextLine() async throws -> String? {
        let handle = try lock.withLock {
            guard let outputHandle else { throw UCIEngineError.transportClosed }
            return outputHandle
        }

        var bytes: [UInt8] = []
        while true {
            guard let data = try handle.read(upToCount: 1), !data.isEmpty else {
                return bytes.isEmpty ? nil : String(decoding: bytes, as: UTF8.self)
            }

            let byte = data[data.startIndex]
            if byte == 10 {
                if bytes.last == 13 {
                    bytes.removeLast()
                }
                return String(decoding: bytes, as: UTF8.self)
            }
            bytes.append(byte)
        }
    }

    public func stop() async {
        lock.withLock {
            inputHandle?.closeFile()
            outputHandle?.closeFile()
            if let process, process.isRunning {
                process.terminate()
            }
            process = nil
            inputHandle = nil
            outputHandle = nil
        }
    }
}

public enum UCIEngineBinaryDiscovery {
    private static let bundledStockfishResourcePath = "Engine/stockfish"

    public static func findExecutable(
        named binaryNames: [String] = ["stockfish", "Stockfish"],
        fileManager: FileManager = .default,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        bundles: [Bundle] = [Bundle.main] + Bundle.allBundles + Bundle.allFrameworks
    ) -> URL? {
        for directory in bundleResourceDirectories(from: bundles) + applicationSupportDirectories(fileManager: fileManager) {
            if let match = firstExecutable(named: binaryNames, in: directory, fileManager: fileManager) {
                return match
            }
        }

        for directory in pathDirectories(environment: environment) {
            if let match = firstExecutable(named: binaryNames, in: directory, fileManager: fileManager) {
                return match
            }
        }

        return nil
    }

    private static func bundleResourceDirectories(from bundles: [Bundle]) -> [URL] {
        var directories: [URL] = []
        var seen = Set<URL>()
        let manifestParentDirectory = URL(fileURLWithPath: bundledStockfishResourcePath)
            .deletingLastPathComponent()
            .relativePath

        for bundle in bundles {
            let candidates = [
                bundle.resourceURL,
                bundle.resourceURL?.appendingPathComponent(manifestParentDirectory, isDirectory: true),
                bundle.url(forResource: "Engine", withExtension: nil),
                bundle.url(forResource: "Engines", withExtension: nil),
                bundle.url(forResource: "Stockfish", withExtension: nil),
            ].compactMap { $0 }

            for candidate in candidates where seen.insert(candidate).inserted {
                directories.append(candidate)
            }
        }

        return directories
    }

    private static func applicationSupportDirectories(fileManager: FileManager) -> [URL] {
        let base = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)

        return [
            base.appendingPathComponent("ChessGame", isDirectory: true),
            base.appendingPathComponent("ChessGame", isDirectory: true)
                .appendingPathComponent("Engines", isDirectory: true),
            base.appendingPathComponent("Stockfish", isDirectory: true),
        ]
    }

    private static func pathDirectories(environment: [String: String]) -> [URL] {
        environment["PATH", default: ""]
            .split(separator: ":", omittingEmptySubsequences: true)
            .map { URL(fileURLWithPath: String($0), isDirectory: true) }
    }

    private static func firstExecutable(
        named binaryNames: [String],
        in directory: URL,
        fileManager: FileManager
    ) -> URL? {
        for name in binaryNames {
            let direct = directory.appendingPathComponent(name)
            if fileManager.isExecutableFile(atPath: direct.path) {
                return direct
            }
        }

        let subdirectories = ["bin", "Engine", "engine", "engines", "Stockfish", "stockfish"]
        for subdirectory in subdirectories {
            for name in binaryNames {
                let candidate = directory
                    .appendingPathComponent(subdirectory, isDirectory: true)
                    .appendingPathComponent(name)
                if fileManager.isExecutableFile(atPath: candidate.path) {
                    return candidate
                }
            }
        }

        return nil
    }
}

enum UCIParser {
    static func parseOption(_ line: String) -> UCIOption? {
        let tokens = line.split(separator: " ").map(String.init)
        guard tokens.count >= 5, tokens[0] == "option", tokens[1] == "name" else {
            return nil
        }
        guard let typeIndex = tokens.firstIndex(of: "type"), typeIndex > 2, typeIndex + 1 < tokens.count else {
            return nil
        }

        let name = tokens[2..<typeIndex].joined(separator: " ")
        let type = tokens[typeIndex + 1]
        let fieldKeywords: Set<String> = ["default", "min", "max", "var"]
        var defaultValue: String?
        var min: Int?
        var max: Int?
        var vars: [String] = []

        var index = typeIndex + 2
        while index < tokens.count {
            let keyword = tokens[index]
            guard fieldKeywords.contains(keyword) else {
                index += 1
                continue
            }

            let valueStart = index + 1
            var valueEnd = valueStart
            while valueEnd < tokens.count, !fieldKeywords.contains(tokens[valueEnd]) {
                valueEnd += 1
            }
            let value = valueStart < valueEnd
                ? tokens[valueStart..<valueEnd].joined(separator: " ")
                : ""

            switch keyword {
            case "default":
                defaultValue = value
            case "min":
                min = Int(value)
            case "max":
                max = Int(value)
            case "var":
                vars.append(value)
            default:
                break
            }

            index = valueEnd
        }

        return UCIOption(name: name, type: type, defaultValue: defaultValue, min: min, max: max, vars: vars)
    }

    static func parseInfo(_ line: String) -> UCIInfo? {
        guard line.hasPrefix("info ") else { return nil }
        let tokens = line.split(separator: " ").map(String.init)
        var info = UCIInfo(rawLine: line)

        var index = 1
        while index < tokens.count {
            switch tokens[index] {
            case "depth":
                info.depth = integer(after: index, in: tokens)
                index += 2
            case "seldepth":
                info.seldepth = integer(after: index, in: tokens)
                index += 2
            case "multipv":
                info.multipv = integer(after: index, in: tokens)
                index += 2
            case "nodes":
                info.nodes = integer(after: index, in: tokens)
                index += 2
            case "nps":
                info.nps = integer(after: index, in: tokens)
                index += 2
            case "time":
                info.timeMilliseconds = integer(after: index, in: tokens)
                index += 2
            case "currmove":
                info.currmove = string(after: index, in: tokens)
                index += 2
            case "score":
                let parsed = parseScore(startingAt: index, tokens: tokens)
                info.score = parsed.score
                index = parsed.nextIndex
            case "pv":
                info.pv = Array(tokens[(index + 1)...])
                index = tokens.count
            case "string":
                info.string = tokens[(index + 1)...].joined(separator: " ")
                index = tokens.count
            default:
                index += 1
            }
        }

        return info
    }

    static func parseBestMove(_ line: String) throws -> UCIBestMove {
        let tokens = line.split(separator: " ").map(String.init)
        guard tokens.count >= 2, tokens[0] == "bestmove" else {
            throw UCIEngineError.invalidBestMove(line)
        }

        let moveText = tokens[1] == "0000" ? nil : tokens[1]
        let move = try moveText.map(parseMove)
        var ponderText: String?
        var ponder: Move?

        if tokens.count >= 4, tokens[2] == "ponder", tokens[3] != "0000" {
            ponderText = tokens[3]
            ponder = try parseMove(tokens[3])
        }

        return UCIBestMove(move: move, moveText: moveText, ponder: ponder, ponderText: ponderText)
    }

    static func parseMove(_ value: String) throws -> Move {
        guard value.count == 4 || value.count == 5 else {
            throw UCIEngineError.invalidMove(value)
        }

        let characters = Array(value)
        let fromText = String(characters[0...1])
        let toText = String(characters[2...3])
        guard let from = Square(algebraic: fromText), let to = Square(algebraic: toText) else {
            throw UCIEngineError.invalidMove(value)
        }

        if characters.count == 5 {
            guard let promotion = promotionType(for: characters[4]) else {
                throw UCIEngineError.invalidMove(value)
            }
            return Move(from: from, to: to, promotion: promotion, flags: [.promotion])
        }

        return Move(from: from, to: to)
    }

    private static func integer(after index: Int, in tokens: [String]) -> Int? {
        guard index + 1 < tokens.count else { return nil }
        return Int(tokens[index + 1])
    }

    private static func string(after index: Int, in tokens: [String]) -> String? {
        guard index + 1 < tokens.count else { return nil }
        return tokens[index + 1]
    }

    private static func parseScore(startingAt index: Int, tokens: [String]) -> (score: UCIScore?, nextIndex: Int) {
        guard index + 2 < tokens.count else {
            return (nil, min(tokens.count, index + 1))
        }

        let kindText = tokens[index + 1]
        guard let value = Int(tokens[index + 2]) else {
            return (nil, index + 3)
        }

        let kind: UCIScore.Kind
        switch kindText {
        case "cp":
            kind = .centipawns(value)
        case "mate":
            kind = .mate(value)
        default:
            return (nil, index + 3)
        }

        var lowerbound = false
        var upperbound = false
        var nextIndex = index + 3
        while nextIndex < tokens.count {
            if tokens[nextIndex] == "lowerbound" {
                lowerbound = true
                nextIndex += 1
            } else if tokens[nextIndex] == "upperbound" {
                upperbound = true
                nextIndex += 1
            } else {
                break
            }
        }

        return (UCIScore(kind: kind, lowerbound: lowerbound, upperbound: upperbound), nextIndex)
    }

    private static func promotionType(for character: Character) -> PieceType? {
        switch character.lowercased() {
        case "q": return .queen
        case "r": return .rook
        case "b": return .bishop
        case "n": return .knight
        default: return nil
        }
    }
}
