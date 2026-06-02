import ChessEngine
import SwiftUI

public struct BoardView: View {
    private let viewModel: GameViewModel?
    private let staticPosition: Position
    private let staticIsFlipped: Bool
    @State private var activeDrag: ActivePieceDrag?
    @State private var animatedMove: AnimatedPieceMove?
    @State private var animatedMoveGeneration = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let assetManifest: ChessUIAssetManifest?

    public init(
        viewModel: GameViewModel,
        assetManifest: ChessUIAssetManifest? = ChessUIAssetManifest.load()
    ) {
        self.viewModel = viewModel
        self.staticPosition = viewModel.position
        self.staticIsFlipped = viewModel.isBoardFlipped
        self.assetManifest = assetManifest
    }

    public init(
        position: Position,
        isFlipped: Bool = false,
        assetManifest: ChessUIAssetManifest? = ChessUIAssetManifest.load()
    ) {
        self.viewModel = nil
        self.staticPosition = position
        self.staticIsFlipped = isFlipped
        self.assetManifest = assetManifest
    }

    public var body: some View {
        GeometryReader { proxy in
            let boardSize = min(proxy.size.width, proxy.size.height)
            let squareSize = boardSize / 8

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
                            piece: displayedPiece(at: square),
                            isSelected: viewModel?.selectedSquare == square,
                            isLastMoveSquare: isLastMoveSquare(square),
                            isCheckSquare: viewModel?.checkSquare == square,
                            isLegalTarget: viewModel?.legalTargetSquares.contains(square) ?? false,
                            isCaptureTarget: isCaptureTarget(square),
                            assetManifest: assetManifest
                        )
                        .aspectRatio(1, contentMode: .fit)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            viewModel?.tapSquare(square)
                        }
                        .gesture(dragGesture(from: square, squareSize: squareSize))
                    }
                }
                .frame(width: boardSize, height: boardSize)

                if let activeDrag {
                    PieceView(piece: activeDrag.piece, assetManifest: assetManifest)
                        .padding(Theme.Spacing.squarePiecePadding)
                        .frame(width: squareSize, height: squareSize)
                        .position(dragPosition(for: activeDrag, squareSize: squareSize))
                        .allowsHitTesting(false)
                        .zIndex(1)
                }

                if let animatedMove {
                    PieceView(piece: animatedMove.piece, assetManifest: assetManifest)
                        .padding(Theme.Spacing.squarePiecePadding)
                        .frame(width: squareSize, height: squareSize)
                        .position(animatedPosition(for: animatedMove, squareSize: squareSize))
                        .allowsHitTesting(false)
                        .zIndex(1.5)
                }

                if let pendingPromotion = viewModel?.pendingPromotion {
                    PromotionPicker(
                        pendingPromotion: pendingPromotion,
                        assetManifest: assetManifest
                    ) { promotion in
                        viewModel?.choosePromotion(promotion)
                    }
                    .frame(width: min(boardSize * 0.78, 360))
                    .position(x: boardSize / 2, y: boardSize / 2)
                    .zIndex(2)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("Chess board")
        .onChange(of: viewModel?.lastMove) { _, move in
            startMoveAnimation(for: move)
        }
        .onChange(of: reduceMotion) { _, isReduceMotionEnabled in
            if isReduceMotionEnabled {
                animatedMove = nil
            }
        }
    }

    private var position: Position {
        viewModel?.position ?? staticPosition
    }

    private var isFlipped: Bool {
        viewModel?.isBoardFlipped ?? staticIsFlipped
    }

    private func displayedPiece(at square: Square) -> Piece? {
        if activeDrag?.from == square {
            return nil
        }
        if animatedMove?.move.to == square {
            return nil
        }

        return position.piece(at: square)
    }

    private func isLastMoveSquare(_ square: Square) -> Bool {
        guard let lastMove = viewModel?.lastMove else { return false }
        return lastMove.from == square || lastMove.to == square
    }

    private func isCaptureTarget(_ square: Square) -> Bool {
        (viewModel?.legalTargetSquares.contains(square) ?? false)
            && position.piece(at: square) != nil
    }

    private func dragGesture(from square: Square, squareSize: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard let viewModel else { return }

                if activeDrag == nil {
                    guard viewModel.beginDrag(from: square),
                          let piece = position.piece(at: square) else {
                        return
                    }

                    activeDrag = ActivePieceDrag(from: square, piece: piece)
                }

                activeDrag?.translation = value.translation
            }
            .onEnded { value in
                guard let viewModel, let activeDrag else { return }

                if let target = targetSquare(
                    forDragFrom: activeDrag.from,
                    translation: value.translation,
                    squareSize: squareSize
                ) {
                    _ = viewModel.dropPiece(from: activeDrag.from, to: target)
                } else {
                    viewModel.cancelDrag()
                }

                self.activeDrag = nil
            }
    }

    private func dragPosition(for drag: ActivePieceDrag, squareSize: CGFloat) -> CGPoint {
        let point = BoardLayout.point(for: drag.from, isFlipped: isFlipped)
        return CGPoint(
            x: (CGFloat(point.column) + 0.5) * squareSize + drag.translation.width,
            y: (CGFloat(point.row) + 0.5) * squareSize + drag.translation.height
        )
    }

    private func animatedPosition(for animatedMove: AnimatedPieceMove, squareSize: CGFloat) -> CGPoint {
        let square = animatedMove.isAtDestination ? animatedMove.move.to : animatedMove.move.from
        let point = BoardLayout.point(for: square, isFlipped: isFlipped)
        return CGPoint(
            x: (CGFloat(point.column) + 0.5) * squareSize,
            y: (CGFloat(point.row) + 0.5) * squareSize
        )
    }

    private func startMoveAnimation(for move: Move?) {
        guard let move, !reduceMotion, let piece = position.piece(at: move.to) else {
            animatedMove = nil
            return
        }

        animatedMoveGeneration += 1
        let generation = animatedMoveGeneration
        animatedMove = AnimatedPieceMove(id: generation, move: move, piece: piece, isAtDestination: false)

        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: Theme.Animation.pieceMoveDuration)) {
                if animatedMove?.id == generation {
                    animatedMove?.isAtDestination = true
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + Theme.Animation.pieceMoveDuration + 0.04) {
            if animatedMove?.id == generation {
                animatedMove = nil
            }
        }
    }

    private func targetSquare(forDragFrom square: Square, translation: CGSize, squareSize: CGFloat) -> Square? {
        let point = BoardLayout.point(for: square, isFlipped: isFlipped)
        let x = (CGFloat(point.column) + 0.5) * squareSize + translation.width
        let y = (CGFloat(point.row) + 0.5) * squareSize + translation.height

        guard x >= 0, x < squareSize * 8, y >= 0, y < squareSize * 8 else {
            return nil
        }

        return BoardLayout.square(
            at: BoardPoint(row: Int(y / squareSize), column: Int(x / squareSize)),
            isFlipped: isFlipped
        )
    }
}

private struct BoardSquareView: View {
    let square: Square
    let point: BoardPoint
    let isFlipped: Bool
    let piece: Piece?
    let isSelected: Bool
    let isLastMoveSquare: Bool
    let isCheckSquare: Bool
    let isLegalTarget: Bool
    let isCaptureTarget: Bool
    let assetManifest: ChessUIAssetManifest?

    var body: some View {
        ZStack {
            squareColor

            if isLastMoveSquare {
                Theme.Palette.boardHighlight.swiftUIColor
            }

            if isCheckSquare {
                Theme.Palette.warning.swiftUIColor.opacity(0.42)
            }

            if let piece {
                PieceView(piece: piece, assetManifest: assetManifest)
                    .padding(Theme.Spacing.squarePiecePadding)
            }

            if isLegalTarget {
                LegalTargetView(isCapture: isCaptureTarget)
            }

            if isSelected {
                RoundedRectangle(cornerRadius: 0)
                    .stroke(SwiftUI.Color.yellow.opacity(0.9), lineWidth: 4)
                    .padding(2)
            }

            CoordinateLabels(point: point, square: square, isFlipped: isFlipped)
        }
        .accessibilityLabel(square.algebraic)
    }

    private var squareColor: SwiftUI.Color {
        BoardLayout.isLightSquare(square)
            ? Theme.Palette.boardLight.swiftUIColor
            : Theme.Palette.boardDark.swiftUIColor
    }
}

private struct LegalTargetView: View {
    let isCapture: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)

            if isCapture {
                Circle()
                    .stroke(SwiftUI.Color.black.opacity(0.28), lineWidth: max(3, size * 0.08))
                    .padding(size * 0.08)
            } else {
                Circle()
                    .fill(SwiftUI.Color.black.opacity(0.28))
                    .frame(width: size * 0.28, height: size * 0.28)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct PromotionPicker: View {
    let pendingPromotion: PendingPromotion
    let assetManifest: ChessUIAssetManifest?
    let onSelect: (PieceType) -> Void

    var body: some View {
        let presentation = PromotionSheetPresentation.make(for: pendingPromotion)

        VStack(alignment: .leading, spacing: 10) {
            if let presentation {
                VStack(alignment: .leading, spacing: 2) {
                    Text(presentation.title)
                        .font(.system(size: Theme.Typography.headingSize, weight: .semibold))
                    Text(presentation.subtitle)
                        .font(.system(size: Theme.Typography.bodySize, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                ForEach(pendingPromotion.options, id: \.self) { pieceType in
                    Button {
                        onSelect(pieceType)
                    } label: {
                        PieceView(
                            piece: Piece(color: pendingPromotion.color, type: pieceType),
                            assetManifest: assetManifest
                        )
                        .padding(Theme.Spacing.squarePiecePadding)
                        .frame(width: 58, height: 58)
                        .background(Theme.Palette.control.swiftUIColor)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Promote to \(pieceType.rawValue)")
                }
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card)
                .stroke(.black.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.24), radius: 10, x: 0, y: 4)
    }
}

private struct ActivePieceDrag: Equatable {
    let from: Square
    let piece: Piece
    var translation: CGSize = .zero
}

private struct AnimatedPieceMove: Equatable {
    let id: Int
    let move: Move
    let piece: Piece
    var isAtDestination: Bool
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
        .system(size: Theme.Typography.coordinateSize, weight: .semibold, design: .rounded)
    }

    private var labelColor: SwiftUI.Color {
        BoardLayout.isLightSquare(square)
            ? Theme.Palette.boardDark.swiftUIColor
            : Theme.Palette.boardLight.swiftUIColor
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
