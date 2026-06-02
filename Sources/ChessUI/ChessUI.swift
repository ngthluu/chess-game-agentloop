// ChessUI - SwiftUI views.

import SwiftUI

public enum ChessUI {
    public static let version = "0.0.1"
}

public struct RootView: View {
    @State private var viewModel = GameViewModel()

    public init() {}

    public var body: some View {
        VStack(spacing: 16) {
            BoardView(position: viewModel.position, isFlipped: viewModel.isBoardFlipped)
                .frame(width: 640, height: 640)

            Button("Flip Board") {
                viewModel.isBoardFlipped.toggle()
            }
        }
        .frame(minWidth: 640, minHeight: 720)
        .padding()
    }
}
