// ChessUI - SwiftUI views scaffold.

import SwiftUI
import ChessEngine
import ChessAI

public enum ChessUI {
    public static let version = "0.0.1"
}

public struct RootView: View {
    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            Text("Chess")
                .font(.system(size: 48, weight: .bold, design: .rounded))
            Text("Scaffold - UI under construction")
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 640, minHeight: 720)
        .padding()
    }
}
