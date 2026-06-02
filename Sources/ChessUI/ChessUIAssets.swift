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
        return bundle.url(
            forResource: fileName.deletingPathExtension,
            withExtension: fileName.pathExtension,
            subdirectory: pieces.basePath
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
        }

        return bundle.url(
            forResource: fileName.deletingPathExtension,
            withExtension: fileName.pathExtension,
            subdirectory: sounds.basePath
        )
    }

    public enum SoundName: Sendable {
        case move
        case capture
    }

    private static func pieceFileName(for piece: Piece) -> String {
        let colorPrefix = piece.color == .white ? "w" : "b"
        return colorPrefix + piece.type.assetSymbol + ".svg"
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
