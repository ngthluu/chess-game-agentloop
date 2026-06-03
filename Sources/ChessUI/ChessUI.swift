// ChessUI - SwiftUI views.

import ChessEngine
import SwiftUI

public enum ChessUI {
    public static let version = "0.0.1"
}

public struct RootView: View {
    @State private var viewModel = GameViewModel()
    @State private var soundPlayer = AVFoundationMoveSoundPlayer()

    public init() {}

    public var body: some View {
        ZStack {
            HStack(spacing: 0) {
                BoardStage(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                SidePanel(viewModel: viewModel)
                    .frame(width: 360)
            }

            if let presentation = GameOverPresentation.make(
                for: viewModel.gameStatus,
                humanSide: viewModel.sideToPlay
            ) {
                GameOverModal(presentation: presentation) {
                    viewModel.newGame()
                }
                .zIndex(3)
            }
        }
        .frame(minWidth: 980, minHeight: 680)
        .background(Theme.Palette.table.swiftUIColor)
        .onChange(of: viewModel.lastMoveSoundEvent) { _, event in
            guard let event else { return }
            soundPlayer.play(event.sound)
        }
    }
}

private struct BoardStage: View {
    let viewModel: GameViewModel

    var body: some View {
        GeometryReader { proxy in
            let boardSize = max(320, min(proxy.size.width - 72, proxy.size.height - 48))

            HStack(spacing: Theme.Spacing.sectionGap) {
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
        .background(Theme.Palette.panel.swiftUIColor)
    }
}

private struct StatusHeader: View {
    let viewModel: GameViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ChessGame")
                        .font(.system(size: Theme.Typography.titleSize, weight: .semibold))
                    Text(statusText)
                        .font(.system(size: Theme.Typography.bodySize, weight: .medium))
                        .foregroundStyle(viewModel.engineErrorMessage == nil ? .secondary : Theme.Palette.warning.swiftUIColor)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 0)

                Text(viewModel.position.sideToMove.displayName)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Theme.Palette.control.swiftUIColor)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
            }
        }
        .padding(Theme.Spacing.panelPadding)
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
                .font(.system(size: Theme.Typography.headingSize, weight: .semibold))
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(spacing: 0) {
                    if viewModel.moveRows.isEmpty {
                        Text("No moves")
                            .font(.system(size: Theme.Typography.bodySize, weight: .medium))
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
        .padding(Theme.Spacing.panelPadding)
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
        .background(row.number.isMultiple(of: 2) ? Theme.Palette.moveStripe.swiftUIColor : .clear)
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
            .font(.system(size: Theme.Typography.moveSize, weight: .semibold))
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
                    .font(.system(size: Theme.Typography.headingSize, weight: .semibold))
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
        .padding(Theme.Spacing.panelPadding)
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
                        .font(.system(size: Theme.Typography.bodySize, weight: .medium))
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
            .foregroundStyle(isWhitePiece ? Theme.Palette.darkText.swiftUIColor : .white)
            .frame(width: 24, height: 24)
            .background(isWhitePiece ? Theme.Palette.lightPiece.swiftUIColor : Theme.Palette.darkPiece.swiftUIColor)
            .clipShape(Circle())
            .overlay(Circle().stroke(.black.opacity(0.12), lineWidth: 1))
    }
}

private struct ControlsPanel: View {
    let viewModel: GameViewModel
    @State private var isAboutPresented = false

    var body: some View {
        VStack(spacing: Theme.Spacing.sectionGap) {
            HStack(spacing: Theme.Spacing.controlGap) {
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

            HStack(spacing: Theme.Spacing.controlGap) {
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

            Button {
                isAboutPresented = true
            } label: {
                Label("About", systemImage: "info.circle")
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
        .padding(Theme.Spacing.panelPadding)
        .sheet(isPresented: $isAboutPresented) {
            AboutPanel()
        }
    }
}

private struct EvalBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let whiteShare: Double

    var body: some View {
        GeometryReader { proxy in
            let whiteHeight = proxy.size.height * whiteShare
            let blackHeight = proxy.size.height - whiteHeight

            VStack(spacing: 0) {
                Rectangle()
                    .fill(Theme.Palette.darkPiece.swiftUIColor)
                    .frame(height: blackHeight)

                Rectangle()
                    .fill(Theme.Palette.lightPiece.swiftUIColor)
                    .frame(height: whiteHeight)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: Theme.Animation.pieceMoveDuration), value: whiteShare)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(.black.opacity(0.18), lineWidth: 1))
        }
        .accessibilityLabel("Evaluation")
    }
}

private struct GameOverModal: View {
    let presentation: GameOverPresentation
    let onRematch: () -> Void

    var body: some View {
        ZStack {
            Theme.Palette.modalScrim.swiftUIColor
                .ignoresSafeArea()

            VStack(spacing: Theme.Spacing.sectionGap) {
                Text(presentation.title)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(titleColor)

                VStack(spacing: 4) {
                    Text(presentation.subtitle)
                        .font(.system(size: Theme.Typography.headingSize, weight: .semibold))
                    Text(presentation.reason)
                        .font(.system(size: Theme.Typography.bodySize, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Button {
                    onRematch()
                } label: {
                    Label(presentation.rematchTitle, systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(22)
            .frame(width: 320)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.modal))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.modal)
                    .stroke(.black.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 22, x: 0, y: 12)
        }
    }

    private var titleColor: SwiftUI.Color {
        switch presentation.result {
        case .win:
            Theme.Palette.accent.swiftUIColor
        case .loss:
            Theme.Palette.warning.swiftUIColor
        case .draw:
            Theme.Palette.darkText.swiftUIColor
        }
    }
}

private struct AboutPanel: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sectionGap) {
            HStack {
                Text("About ChessGame")
                    .font(.system(size: Theme.Typography.titleSize, weight: .semibold))
                Spacer(minLength: 0)
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Credits")
                    .font(.system(size: Theme.Typography.headingSize, weight: .semibold))
                Text("Stockfish chess engine, GPLv3.")
                Text("cburnett chess piece set.")
                Text("This app runs 100% offline. The bundled engine, pieces, and sounds are local assets.")
            }
            .font(.system(size: Theme.Typography.bodySize, weight: .medium))
            .foregroundStyle(Theme.Palette.darkText.swiftUIColor)
        }
        .padding(Theme.Spacing.panelPadding)
        .frame(width: 360)
        .background(Theme.Palette.panel.swiftUIColor)
    }
}
