import SwiftUI
import ChessUI

@main
struct ChessGameApp: App {
    var body: some Scene {
        WindowGroup("Chess") {
            RootView()
        }
        .defaultSize(width: 1120, height: 760)
        .windowResizability(.contentSize)
    }
}
