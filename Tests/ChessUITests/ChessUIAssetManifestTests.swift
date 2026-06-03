import ChessEngine
import XCTest
@testable import ChessUI

final class ChessUIAssetManifestTests: XCTestCase {
    func testFlattenedBundleRootAssetsResolveForPiecesAndSounds() throws {
        let bundleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChessUIAssetManifestTests-\(UUID().uuidString)")
            .appendingPathExtension("bundle")
        defer {
            try? FileManager.default.removeItem(at: bundleURL)
        }

        try FileManager.default.createDirectory(at: bundleURL, withIntermediateDirectories: true)
        try write(Self.infoPlist, to: bundleURL.appendingPathComponent("Info.plist"))
        try write(Self.assetsManifest, to: bundleURL.appendingPathComponent("assets-manifest.json"))
        try write("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1 1\"></svg>", to: bundleURL.appendingPathComponent("wK.svg"))
        try Data([0x49, 0x44, 0x33]).write(to: bundleURL.appendingPathComponent("move.mp3"))

        let bundle = try XCTUnwrap(Bundle(path: bundleURL.path))
        let manifest = try XCTUnwrap(ChessUIAssetManifest.load(bundle: bundle))

        XCTAssertNotNil(manifest.pieceURL(for: Piece(color: .white, type: .king), bundle: bundle))
        XCTAssertNotNil(manifest.soundURL(for: .move, bundle: bundle))
    }

    private func write(_ string: String, to url: URL) throws {
        try string.data(using: .utf8)?.write(to: url)
    }

    private static let infoPlist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>CFBundleIdentifier</key>
        <string>local.ChessUIAssetManifestTests</string>
        <key>CFBundlePackageType</key>
        <string>BNDL</string>
    </dict>
    </plist>
    """

    private static let assetsManifest = """
    {
      "stockfish": {
        "version": "test",
        "resourcePath": "stockfish"
      },
      "pieces": {
        "set": "cburnett",
        "license": "GPL-2.0-or-later",
        "basePath": "Pieces/cburnett",
        "files": ["wK.svg"]
      },
      "sounds": {
        "set": "standard",
        "license": "test",
        "basePath": "Sounds/standard",
        "move": "move.mp3",
        "capture": "capture.mp3"
      }
    }
    """
}
