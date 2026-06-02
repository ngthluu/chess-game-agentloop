import ChessEngine
import SwiftUI

public struct BoardView: View {
    public let position: Position
    public let isFlipped: Bool

    private let assetManifest: ChessUIAssetManifest?

    public init(
        position: Position,
        isFlipped: Bool = false,
        assetManifest: ChessUIAssetManifest? = ChessUIAssetManifest.load()
    ) {
        self.position = position
        self.isFlipped = isFlipped
        self.assetManifest = assetManifest
    }

    public var body: some View {
        GeometryReader { proxy in
            let boardSize = min(proxy.size.width, proxy.size.height)

            ZStack {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 8),
                    spacing: 0
                ) {
                    ForEach(0..<64, id: \.self) { index in
                        let point = BoardPoint(row: index / 8, column: index % 8)
                        let square = BoardLayout.square(at: point, isFlipped: isFlipped)
                        BoardSquareView(
                            square: square,
                            point: point,
                            isFlipped: isFlipped,
                            piece: position.piece(at: square),
                            assetManifest: assetManifest
                        )
                        .aspectRatio(1, contentMode: .fit)
                    }
                }
                .frame(width: boardSize, height: boardSize)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("Chess board")
    }
}

private struct BoardSquareView: View {
    let square: Square
    let point: BoardPoint
    let isFlipped: Bool
    let piece: Piece?
    let assetManifest: ChessUIAssetManifest?

    var body: some View {
        ZStack {
            squareColor

            if let piece {
                PieceView(piece: piece, assetManifest: assetManifest)
                    .padding(6)
            }

            CoordinateLabels(point: point, square: square, isFlipped: isFlipped)
        }
        .accessibilityLabel(square.algebraic)
    }

    private var squareColor: SwiftUI.Color {
        BoardLayout.isLightSquare(square)
            ? SwiftUI.Color(red: 0.93, green: 0.93, blue: 0.82)
            : SwiftUI.Color(red: 0.47, green: 0.60, blue: 0.33)
    }
}

private struct CoordinateLabels: View {
    let point: BoardPoint
    let square: Square
    let isFlipped: Bool

    var body: some View {
        VStack {
            HStack {
                if point.column == 0 {
                    Text(BoardLayout.rankLabel(forRow: point.row, isFlipped: isFlipped))
                        .font(coordinateFont)
                        .foregroundStyle(labelColor)
                        .padding(.leading, 4)
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            HStack {
                Spacer(minLength: 0)
                if point.row == 7 {
                    Text(BoardLayout.fileLabel(forColumn: point.column, isFlipped: isFlipped))
                        .font(coordinateFont)
                        .foregroundStyle(labelColor)
                        .padding(.trailing, 4)
                        .padding(.bottom, 2)
                }
            }
        }
    }

    private var coordinateFont: Font {
        .system(size: 12, weight: .semibold, design: .rounded)
    }

    private var labelColor: SwiftUI.Color {
        BoardLayout.isLightSquare(square)
            ? SwiftUI.Color(red: 0.47, green: 0.60, blue: 0.33)
            : SwiftUI.Color(red: 0.93, green: 0.93, blue: 0.82)
    }
}

private struct PieceView: View {
    let piece: Piece
    let assetManifest: ChessUIAssetManifest?

    var body: some View {
        if let url = assetManifest?.pieceURL(for: piece) {
            AssetPieceView(url: url, accessibilityName: piece.accessibilityName)
        } else {
            Text(piece.unicodeSymbol)
                .font(.system(size: 48, weight: .regular))
                .minimumScaleFactor(0.2)
                .lineLimit(1)
                .foregroundStyle(piece.color == .white ? .white : .black)
                .shadow(color: .black.opacity(piece.color == .white ? 0.35 : 0), radius: 1, x: 0, y: 1)
                .accessibilityLabel(piece.accessibilityName)
        }
    }
}

#if os(macOS)
import AppKit
import WebKit

private struct AssetPieceView: View {
    let url: URL
    let accessibilityName: String

    var body: some View {
        if let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel(accessibilityName)
        } else {
            SVGImageView(url: url)
                .accessibilityLabel(accessibilityName)
        }
    }
}

private struct SVGImageView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isHidden = true
        webView.navigationDelegate = context.coordinator
        webView.wantsLayer = true
        webView.layer?.backgroundColor = NSColor.clear.cgColor
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedURL != url else { return }
        context.coordinator.loadedURL = url
        context.coordinator.webView = webView
        webView.isHidden = true
        webView.loadHTMLString(Self.html(for: url), baseURL: url.deletingLastPathComponent())
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedURL: URL?
        weak var webView: WKWebView?

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.isHidden = false
        }
    }

    private static func html(for url: URL) -> String {
        """
        <!doctype html>
        <html>
          <head>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>
              html, body { margin: 0; width: 100%; height: 100%; overflow: hidden; background: transparent; }
              img { display: block; width: 100%; height: 100%; object-fit: contain; }
            </style>
          </head>
          <body><img src="\(url.lastPathComponent)" alt=""></body>
        </html>
        """
    }
}
#else
private struct AssetPieceView: View {
    let url: URL
    let accessibilityName: String

    var body: some View {
        EmptyView()
            .accessibilityLabel(accessibilityName)
    }
}
#endif

private extension Piece {
    var unicodeSymbol: String {
        switch (color, type) {
        case (.white, .king):
            "♔"
        case (.white, .queen):
            "♕"
        case (.white, .rook):
            "♖"
        case (.white, .bishop):
            "♗"
        case (.white, .knight):
            "♘"
        case (.white, .pawn):
            "♙"
        case (.black, .king):
            "♚"
        case (.black, .queen):
            "♛"
        case (.black, .rook):
            "♜"
        case (.black, .bishop):
            "♝"
        case (.black, .knight):
            "♞"
        case (.black, .pawn):
            "♟"
        }
    }

    var accessibilityName: String {
        "\(color.rawValue) \(type.rawValue)"
    }
}
