// ChessUI - SwiftUI views.

import ChessEngine
import SwiftUI

public enum ChessUI {
    public static let version = "0.0.1"
}

public struct RootView: View {
    @State private var viewModel = GameViewModel()

    public init() {}

    public var body: some View {
        HStack(spacing: 0) {
            BoardStage(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            SidePanel(viewModel: viewModel)
                .frame(width: 360)
        }
        .frame(minWidth: 980, minHeight: 680)
        .background(AppColor.table)
    }
}

private struct BoardStage: View {
    let viewModel: GameViewModel

    var body: some View {
        GeometryReader { proxy in
            let boardSize = max(320, min(proxy.size.width - 72, proxy.size.height - 48))

            HStack(spacing: 14) {
                EvalBar(whiteShare: viewModel.evalBarWhiteShare)
                    .frame(width: 24, height: boardSize)

                BoardView(viewModel: viewModel)
                    .frame(width: boardSize, height: boardSize)
                    .shadow(color: .black.opacity(0.24), radius: 18, x: 0, y: 10)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct SidePanel: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(spacing: 0) {
            StatusHeader(viewModel: viewModel)

            Divider()

            MoveList(viewModel: viewModel)
                .frame(maxHeight: .infinity)

            Divider()

            CapturesPanel(viewModel: viewModel)

            Divider()

            ControlsPanel(viewModel: viewModel)
        }
        .background(AppColor.panel)
    }
}

private struct StatusHeader: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ChessGame")
                        .font(.system(size: 20, weight: .semibold))
                    Text(statusText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(viewModel.engineErrorMessage == nil ? .secondary : SwiftUI.Color.red)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 0)

                Text(viewModel.position.sideToMove.displayName)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppColor.control)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(18)
    }

    private var statusText: String {
        if viewModel.isEngineThinking {
            return "AI thinking..."
        }
        if let engineErrorMessage = viewModel.engineErrorMessage {
            return engineErrorMessage
        }
        return viewModel.gameStatus.displayText
    }
}

private struct MoveList: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Moves")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(spacing: 0) {
                    if viewModel.moveRows.isEmpty {
                        Text("No moves")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    } else {
                        ForEach(viewModel.moveRows) { row in
                            MoveRow(row: row)
                        }
                    }
                }
            }
            .scrollIndicators(.visible)
        }
        .padding(18)
    }
}

private struct MoveRow: View {
    let row: MoveListRow

    var body: some View {
        HStack(spacing: 10) {
            Text("\(row.number).")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .trailing)

            MoveSANText(row.whiteSAN)
            MoveSANText(row.blackSAN)
        }
        .frame(height: 30)
        .padding(.horizontal, 8)
        .background(row.number.isMultiple(of: 2) ? AppColor.moveStripe : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

private struct MoveSANText: View {
    let san: String?

    init(_ san: String?) {
        self.san = san
    }

    var body: some View {
        Text(san ?? "")
            .font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CapturesPanel: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Material")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                Text(viewModel.materialDiffText)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
            }

            CapturedPiecesRow(
                label: "White captured",
                isWhitePiece: false,
                pieces: viewModel.capturedBlackPieces
            )

            CapturedPiecesRow(
                label: "Black captured",
                isWhitePiece: true,
                pieces: viewModel.capturedWhitePieces
            )
        }
        .padding(18)
    }
}

private struct CapturedPiecesRow: View {
    let label: String
    let isWhitePiece: Bool
    let pieces: [PieceType]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 5) {
                if pieces.isEmpty {
                    Text("None")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                        CapturedPieceToken(piece: piece, isWhitePiece: isWhitePiece)
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(height: 28)
        }
    }
}

private struct CapturedPieceToken: View {
    let piece: PieceType
    let isWhitePiece: Bool

    var body: some View {
        Text(piece.displaySymbol)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(isWhitePiece ? AppColor.darkText : .white)
            .frame(width: 24, height: 24)
            .background(isWhitePiece ? AppColor.lightPiece : AppColor.darkPiece)
            .clipShape(Circle())
            .overlay(Circle().stroke(.black.opacity(0.12), lineWidth: 1))
    }
}

private struct ControlsPanel: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Button {
                    viewModel.newGame()
                } label: {
                    Label("New Game", systemImage: "plus.circle")
                }

                Button(role: .destructive) {
                    viewModel.resign()
                } label: {
                    Label("Resign", systemImage: "flag")
                }
                .disabled(!viewModel.gameStatus.isActive)
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(viewModel.moveHistory.isEmpty)

                Button {
                    viewModel.flip()
                } label: {
                    Label("Flip", systemImage: "arrow.triangle.2.circlepath")
                }
            }

            Picker(
                "Difficulty",
                selection: Binding(
                    get: { viewModel.difficulty },
                    set: { viewModel.setDifficulty($0) }
                )
            ) {
                ForEach(1...10, id: \.self) { level in
                    Text("Level \(level)").tag(level)
                }
            }
            .pickerStyle(.menu)

            Picker(
                "Side",
                selection: Binding(
                    get: { viewModel.sideToPlay },
                    set: { viewModel.setSide($0) }
                )
            ) {
                ForEach(viewModel.sideChoices, id: \.self) { color in
                    Text(color.displayName).tag(color)
                }
            }
            .pickerStyle(.segmented)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(18)
    }
}

private struct EvalBar: View {
    let whiteShare: Double

    var body: some View {
        GeometryReader { proxy in
            let whiteHeight = proxy.size.height * whiteShare
            let blackHeight = proxy.size.height - whiteHeight

            VStack(spacing: 0) {
                Rectangle()
                    .fill(AppColor.darkPiece)
                    .frame(height: blackHeight)

                Rectangle()
                    .fill(AppColor.lightPiece)
                    .frame(height: whiteHeight)
            }
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(.black.opacity(0.18), lineWidth: 1))
        }
        .accessibilityLabel("Evaluation")
    }
}

private enum AppColor {
    static let table = SwiftUI.Color(red: 0.18, green: 0.20, blue: 0.18)
    static let panel = SwiftUI.Color(red: 0.94, green: 0.94, blue: 0.90)
    static let control = SwiftUI.Color(red: 0.86, green: 0.88, blue: 0.80)
    static let moveStripe = SwiftUI.Color.black.opacity(0.045)
    static let lightPiece = SwiftUI.Color(red: 0.97, green: 0.96, blue: 0.88)
    static let darkPiece = SwiftUI.Color(red: 0.16, green: 0.17, blue: 0.16)
    static let darkText = SwiftUI.Color(red: 0.12, green: 0.13, blue: 0.12)
}
