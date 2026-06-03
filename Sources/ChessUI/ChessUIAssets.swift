import ChessEngine
import Foundation

public struct ChessUIAssetManifest: Decodable, Sendable {
    public struct Stockfish: Decodable, Sendable {
        public let version: String
        public let resourcePath: String
    }

    public struct Pieces: Decodable, Sendable {
        public let set: String
        public let license: String
        public let basePath: String
        public let files: [String]
    }

    public struct Sounds: Decodable, Sendable {
        public let set: String
        public let license: String
        public let basePath: String
        public let move: String
        public let capture: String
        public let check: String?
        public let castle: String?
        public let promotion: String?
        public let gameEnd: String?
    }

    public let stockfish: Stockfish
    public let pieces: Pieces
    public let sounds: Sounds

    public static func load() -> ChessUIAssetManifest? {
        load(bundle: .module)
    }

    public static func load(bundle: Bundle) -> ChessUIAssetManifest? {
        guard let url = bundle.url(forResource: "assets-manifest", withExtension: "json") else {
            return nil
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(ChessUIAssetManifest.self, from: data)
        } catch {
            return nil
        }
    }

    public func pieceURL(for piece: Piece) -> URL? {
        pieceURL(for: piece, bundle: .module)
    }

    public func pieceURL(for piece: Piece, bundle: Bundle) -> URL? {
        let fileName = Self.pieceFileName(for: piece)
        guard pieces.files.contains(fileName) else { return nil }
        return resourceURL(
            fileName: fileName,
            subdirectory: pieces.basePath,
            bundle: bundle
        )
    }

    public func soundURL(named name: SoundName) -> URL? {
        soundURL(named: name, bundle: .module)
    }

    public func soundURL(named name: SoundName, bundle: Bundle) -> URL? {
        let fileName: String
        switch name {
        case .move:
            fileName = sounds.move
        case .capture:
            fileName = sounds.capture
        case .check:
            guard let check = sounds.check else { return nil }
            fileName = check
        case .castle:
            guard let castle = sounds.castle else { return nil }
            fileName = castle
        case .promotion:
            guard let promotion = sounds.promotion else { return nil }
            fileName = promotion
        case .gameEnd:
            guard let gameEnd = sounds.gameEnd else { return nil }
            fileName = gameEnd
        }

        return resourceURL(
            fileName: fileName,
            subdirectory: sounds.basePath,
            bundle: bundle
        )
    }

    public func soundURL(for sound: MoveSound) -> URL? {
        soundURL(for: sound, bundle: .module)
    }

    public func soundURL(for sound: MoveSound, bundle: Bundle) -> URL? {
        switch sound {
        case .move:
            return soundURL(named: .move, bundle: bundle)
        case .capture:
            return soundURL(named: .capture, bundle: bundle)
        case .check:
            return soundURL(named: .check, bundle: bundle)
        case .castle:
            return soundURL(named: .castle, bundle: bundle)
        case .promotion:
            return soundURL(named: .promotion, bundle: bundle)
        case .gameEnd:
            return soundURL(named: .gameEnd, bundle: bundle)
        }
    }

    public func availableSounds() -> Set<MoveSound> {
        availableSounds(bundle: .module)
    }

    public func availableSounds(bundle: Bundle) -> Set<MoveSound> {
        Set(MoveSound.allCases.filter { soundURL(for: $0, bundle: bundle) != nil })
    }

    public enum SoundName: Sendable {
        case move
        case capture
        case check
        case castle
        case promotion
        case gameEnd
    }

    private static func pieceFileName(for piece: Piece) -> String {
        let colorPrefix = piece.color == .white ? "w" : "b"
        return colorPrefix + piece.type.assetSymbol + ".svg"
    }

    private func resourceURL(fileName: String, subdirectory: String, bundle: Bundle) -> URL? {
        let resourceName = fileName.deletingPathExtension
        let resourceExtension = fileName.pathExtension

        return bundle.url(
            forResource: resourceName,
            withExtension: resourceExtension,
            subdirectory: subdirectory
        ) ?? bundle.url(
            forResource: resourceName,
            withExtension: resourceExtension
        )
    }
}

private extension PieceType {
    var assetSymbol: String {
        switch self {
        case .king:
            "K"
        case .queen:
            "Q"
        case .rook:
            "R"
        case .bishop:
            "B"
        case .knight:
            "N"
        case .pawn:
            "P"
        }
    }
}

private extension String {
    var pathExtension: String {
        (self as NSString).pathExtension
    }

    var deletingPathExtension: String {
        (self as NSString).deletingPathExtension
    }
}
