import SwiftUI
import ChessUI

@main
struct ChessGameApp: App {
    var body: some Scene {
        WindowGroup("Chess") {
            RootView()
        }
        .windowResizability(.contentSize)
    }
}
